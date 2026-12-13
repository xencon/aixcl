#!/usr/bin/env bash
# Docker and Docker Compose utility functions

# Source common functions
# shellcheck disable=SC1091
source "${BASH_SOURCE%/*}/common.sh"

# Get script directory (repo root)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SERVICES_DIR="${SCRIPT_DIR}/services"

# Allow custom Docker Compose file via environment variable
COMPOSE_FILE=${COMPOSE_FILE:-docker-compose.yml}

# Sanitize COMPOSE_FILE
# Reject any value containing non-alphanumeric, dash, underscore, dot or slash
# Updated regex to properly handle file paths and prevent directory traversal
if [[ ! "$COMPOSE_FILE" =~ ^[A-Za-z0-9._/-]+$ ]] || [[ "$COMPOSE_FILE" =~ \.\. ]] || [[ "$COMPOSE_FILE" =~ ^/ ]]; then
    echo "❌ Invalid COMPOSE_FILE value: $COMPOSE_FILE" >&2
    echo "   Allowed characters: A-Z, a-z, 0-9, ., _, -, /" >&2
    echo "   Cannot start with / or contain .." >&2
    exit 1
fi

COMPOSE_CMD=()
COMPOSE_WORKDIR="${SERVICES_DIR}"

# Build docker-compose command with optional GPU and ARM overrides if present
# Podman is preferred over Docker for rootless security
set_compose_cmd() {
    # Runtime, GPU and socket probes cost ~1.5s per call (podman info,
    # nvidia-smi, dpkg -l, ...) and nothing they detect changes within one
    # CLI invocation, so detect once per process (#2126).
    if [ "${_AIXCL_COMPOSE_CMD_READY:-}" = "$$" ] && [ ${#COMPOSE_CMD[@]} -gt 0 ]; then
        return 0
    fi

    local files=( -f "${SERVICES_DIR}/${COMPOSE_FILE}" )

    # Check for ARM64 architecture
    if is_arm64 && [ -f "${SERVICES_DIR}/docker-compose.arm.yml" ]; then
        if [ "${AIXCL_VERBOSE:-0}" = "1" ]; then
            echo "Detected ARM64 architecture. Enabling ARM platform overrides."
        fi
        files+=( -f "${SERVICES_DIR}/docker-compose.arm.yml" )
    fi

    # Detect container runtime first — GPU overlay selection depends on it
    local cmd=()
    local bin="docker"

    # Podman preferred for rootless security
    if command -v podman &>/dev/null && podman info &>/dev/null; then
        if command -v podman-compose &>/dev/null; then
            bin="podman"
            cmd=(podman-compose)
            [ "${AIXCL_VERBOSE:-0}" = "1" ] && echo "Using Podman (rootless mode) with podman-compose"
        else
            echo "⚠️  Podman found but podman-compose not installed" >&2
            echo "   Install: pip3 install podman-compose" >&2
            echo "   Falling back to Docker..." >&2
        fi
    fi

    # Docker fallback
    if [[ "$bin" == "docker" ]]; then
        if command -v docker &>/dev/null; then
            [ "${AIXCL_VERBOSE:-0}" = "1" ] && echo "Using Docker (daemon mode)"
        else
            echo "❌ Error: Neither Podman nor Docker found. Cannot continue." >&2
            exit 1
        fi
    fi

    # Export DOCKER_BIN for use in other scripts
    export DOCKER_BIN="$bin"
    if [ "${AIXCL_VERBOSE:-0}" = "1" ]; then
        echo "Using container engine: $DOCKER_BIN"
    fi

    # Check for NVIDIA GPU hardware AND toolkit availability
    # Runtime must be detected above before this block runs
    if has_nvidia && has_nvidia_container_toolkit && [ -f "${SERVICES_DIR}/docker-compose.gpu.yml" ]; then
        if [ "${AIXCL_VERBOSE:-0}" = "1" ]; then
            echo "Detected NVIDIA GPU hardware and Container Toolkit. Enabling GPU overrides."
        fi
        files+=( -f "${SERVICES_DIR}/docker-compose.gpu.yml" )
        # Podman ignores deploy.resources.reservations.devices — load CDI overlay instead
        if [[ "$bin" == "podman" ]] && [ -f "${SERVICES_DIR}/docker-compose.gpu-podman.yml" ]; then
            if [ "${AIXCL_VERBOSE:-0}" = "1" ]; then
                echo "Podman runtime detected: enabling CDI GPU device overlay."
            fi
            files+=( -f "${SERVICES_DIR}/docker-compose.gpu-podman.yml" )
        fi
    else
        if [ "${AIXCL_VERBOSE:-0}" = "1" ]; then
            echo "No NVIDIA GPU support detected. Running without GPU overrides."
        fi
    fi

    if [ ${#cmd[@]} -eq 0 ]; then
        if command -v docker &>/dev/null && docker compose version &> /dev/null; then
            cmd=(docker compose)
        elif command -v docker-compose &>/dev/null; then
            cmd=(docker-compose)
        elif command -v podman-compose &>/dev/null; then
            cmd=(podman-compose)
        else
            echo "❌ Error: No Docker Compose compatible tool found (docker compose, docker-compose, or podman-compose)" >&2
            exit 1
        fi
    fi

    COMPOSE_CMD=("${cmd[@]}" -p "aixcl" "${files[@]}")
    COMPOSE_WORKDIR="${SERVICES_DIR}"
    _AIXCL_COMPOSE_CMD_READY="$$"

    # Set and export DOCKER_SOCK for use in docker-compose files
    DOCKER_SOCK=$(get_docker_sock)
    export DOCKER_SOCK
    if [ "${AIXCL_VERBOSE:-0}" = "1" ]; then
        echo "Using Docker socket: $DOCKER_SOCK"
    fi
}

# Helper function to run docker-compose commands from the services directory
# Filters out verbose podman-compose output (env vars, volumes, JSON config)
# Only shows errors and important status messages
run_compose() {
    if [ -z "${COMPOSE_WORKDIR:-}" ]; then
        echo "❌ Error: COMPOSE_WORKDIR is not set. Please call set_compose_cmd() first." >&2
        return 1
    fi
    if [ ! -d "${COMPOSE_WORKDIR}" ]; then
        echo "❌ Error: Services directory does not exist: ${COMPOSE_WORKDIR}" >&2
        return 1
    fi
    # Export ENABLE_DB_STORAGE explicitly if it's set, to ensure it's available to docker-compose
    # This fixes the issue where the variable might not be visible in the subshell
    if [ -n "${ENABLE_DB_STORAGE:-}" ]; then
        export ENABLE_DB_STORAGE
    fi

    # Run compose command and filter output in real-time.
    # Only show lines that look like actual status messages or errors.
    # Suppress: JSON fragments, flag lines, command traces, merged-command
    # dumps, image pull blob noise, bare container IDs, and the benign
    # podman-compose create/start fallback pair (name collision on an
    # existing container followed by a successful "podman start"). Real
    # errors do not match these narrow patterns and always pass through.
    # VAULT_TOKEN is scrubbed from the compose environment on purpose.
    # podman-compose hashes the fully-interpolated compose model and
    # force-recreates every container in scope (dependencies included,
    # regardless of --no-deps) whenever any existing container's hash label
    # differs from the current model. stack start exports VAULT_TOKEN midway
    # through its phased bring-up, so letting compose interpolate it changes
    # the project hash between phases and tears down running services --
    # including Vault itself, which then reseals (issue #1788). Containers
    # that need the token (vault agents) receive it via direct container
    # runs in stack.sh instead.
    (cd "${COMPOSE_WORKDIR}" && env -u VAULT_TOKEN "${COMPOSE_CMD[@]}" "$@" 2>&1) | \
    awk '
        # -- Stateful: suppress merged-command dumps ------------------------
        # podman-compose echoes "** merged:" followed by the merged command
        # content (which can be a multi-line inline script). Skip until a
        # result-style line appears, then fall through to normal rules.
        /^[[:space:]]*\*\* merged:/ { inmerged=1; next }
        inmerged == 1 {
            if ($0 ~ /^(podman |Error|exit code:)/ || ($0 ~ /^[0-9a-f]+$/ && length($0) == 64)) {
                inmerged=0
            } else {
                next
            }
        }
        # -- Stateful: suppress podman run command echoes --------------------
        # On fresh container creation podman-compose echoes the full
        # "podman run ..." command. For services with inline entrypoint
        # scripts (e.g. the GPU ollama privilege-drop block) that echo
        # spans many lines. Skip until a result-style line appears
        # (container ID, WARN, Error, or the next podman command).
        /^podman run/ { inrun=1; next }
        inrun == 1 {
            if ($0 ~ /^(podman |Error|WARN|exit code:)/ || ($0 ~ /^[0-9a-f]+$/ && length($0) == 64)) {
                inrun=0
            } else {
                next
            }
        }
        # -- Stateful: benign name-collision fallback -----------------------
        # "Error: ... name already in use" + "podman start NAME" + bare NAME
        # is podman-compose reusing an existing container. Self-healing noise.
        /^Error: creating container storage: the container name .* is already in use/ { next }
        /^podman start [A-Za-z0-9._-]+$/ { pending_start=$3; next }
        pending_start != "" {
            if ($0 == pending_start) { pending_start=""; next }
            pending_start=""
        }
        # -- Stateful: teardown command echoes ------------------------------
        # podman-compose echoes "podman stop -t N NAME" / "podman rm NAME"
        # and podman prints NAME on success. Suppress both; a failed
        # stop/rm prints an Error line instead of NAME, which passes through.
        /^podman (stop -t [0-9]+|rm) [A-Za-z0-9._-]+$/ { pending_teardown=$NF; next }
        pending_teardown != "" {
            if ($0 == pending_teardown) { pending_teardown=""; next }
            pending_teardown=""
        }
        # -- Image pull noise -> concise progress ---------------------------
        /^podman pull / { print "  Pulling " $3; next }
        /^Trying to pull / { next }
        /^Getting image source signatures/ { next }
        /^Copying (blob|config) / { next }
        /^Writing manifest to image destination/ { next }
        # -- Bare container IDs (create/start results) ----------------------
        /^[0-9a-f]+$/ && length($0) == 64 { next }
        # -- JSON fragments and command flags -------------------------------
        /^[[:space:]]*-[ev][[:space:]]/ { next }
        /^[[:space:]]*--/ { next }
        /^[[:space:]]*\{/ { next }
        /^[[:space:]]*\}/ { next }
        /^[[:space:]]*\[/ { next }
        /^[[:space:]]*\]/ { next }
        /^[[:space:]]*"/ { next }
        /^[[:space:]]*\x27/ { next }
        /^[[:space:]]*,[[:space:]]*$/ { next }
        /^[[:space:]]*\}[,[:space:]]*$/ { next }
        /^[[:space:]]*\][,[:space:]]*$/ { next }
        # -- podman-compose chatter ------------------------------------------
        /^[[:space:]]*\*\* / { next }
        /^\[.podman/ { next }
        /^exit code:/ { next }
        /^podman volume/ { next }
        /^recreating:/ { next }
        /^podman-compose version:/ { next }
        /^using podman version:/ { next }
        # Print everything else
        { print }
    '

    return ${PIPESTATUS[0]:-0}
}

# Anchored ERE matching a container name for one service, or for an
# alternation of services ("a|b|c"): the exact name, or the hash-prefixed
# names podman-compose can leave behind ("a9f302029b81_ollama",
# "proj_a9f302029b81_ollama"). Always anchored at both ends so unrelated
# containers that merely contain a service name ("my-postgres") never match.
aixcl_container_name_regex() {
    printf '^([0-9a-f]+_|[A-Za-z0-9._-]*_[0-9a-f]+_)?(%s)$' "$1"
}

# Print the names of running containers that belong to the AIXCL stack.
# Membership is by exact (anchored) service name, not substring and not
# compose label: the Vault agents are started by direct container runs and
# carry no compose project label (#2126).
aixcl_running_containers() {
    _aixcl_filter_names < <("${DOCKER_BIN:-docker}" ps --format '{{.Names}}' 2>/dev/null)
}

# Keep only AIXCL container names from a list on stdin (see above).
_aixcl_filter_names() {
    local svc names=()
    for svc in "${ALL_SERVICES[@]}"; do
        [ "$svc" = "engine" ] && continue
        names+=("$svc")
    done
    local alternation
    alternation=$(IFS='|'; echo "${names[*]}")
    grep -E "$(aixcl_container_name_regex "$alternation")" || true
}

# Print AIXCL containers that exist but are not running: exited after a host
# shutdown (e.g. WSL) or never cleaned up. On Podman this also lists
# storage-only orphans, prefixed "storage:", which `ps -a` does not show but
# which still hold the name ("creating container storage: name already in
# use", #2161).
aixcl_stale_containers() {
    local bin="${DOCKER_BIN:-docker}"
    local running all
    running=$(aixcl_running_containers | LC_ALL=C sort -u)
    all=$(_aixcl_filter_names < <("$bin" ps -a --format '{{.Names}}' 2>/dev/null) | LC_ALL=C sort -u)
    LC_ALL=C comm -13 <(printf '%s\n' "$running") <(printf '%s\n' "$all") | sed '/^$/d'
    if [ "$(basename "$bin")" = "podman" ]; then
        local external
        external=$(_aixcl_filter_names < <("$bin" ps -a --external --format '{{.Names}}' 2>/dev/null) | LC_ALL=C sort -u)
        LC_ALL=C comm -13 <(printf '%s\n' "$all") <(printf '%s\n' "$external") \
            | sed '/^$/d; s/^/storage:/'
    fi
}

# Remove every stale AIXCL container (see aixcl_stale_containers). Running
# containers are never touched. Compose depends_on becomes a hard container
# dependency, and the engine refuses to remove a container while one that
# depends on it still exists (postgres before postgres-exporter, vault
# before its agents), so removal runs in passes until everything is gone or
# a pass removes nothing. Prints what it removes; returns 1 and names each
# container it could not remove, instead of hiding it (#2161).
aixcl_remove_stale_containers() {
    local bin="${DOCKER_BIN:-docker}"
    local entry name list_args removed pending=()
    readarray -t pending < <(aixcl_stale_containers)
    while [ "${#pending[@]}" -gt 0 ]; do
        local left=()
        removed=0
        for entry in "${pending[@]}"; do
            [ -n "$entry" ] || continue
            if [[ "$entry" == storage:* ]]; then
                name="${entry#storage:}"
                "$bin" rm --storage "$name" >/dev/null 2>&1 || true
                list_args=(ps -a --external)
            else
                name="$entry"
                "$bin" rm -f "$name" >/dev/null 2>&1 || true
                list_args=(ps -a)
            fi
            if "$bin" "${list_args[@]}" --format '{{.Names}}' 2>/dev/null | grep -qxF "$name"; then
                left+=("$entry")
            else
                echo "   Removed leftover container ${name}"
                removed=1
            fi
        done
        pending=("${left[@]}")
        [ "$removed" -eq 1 ] || break
    done
    [ "${#pending[@]}" -eq 0 ] && return 0
    for entry in "${pending[@]}"; do
        name="${entry#storage:}"
        echo "   Error: could not remove leftover container ${name}" >&2
        echo "   Remove it manually: ${bin} rm -f ${name}" >&2
    done
    return 1
}

# Remove containers of retired services (RETIRED_SERVICES in common.sh),
# running or not, so an upgrade leaves none behind. Prints each removal.
aixcl_remove_retired_containers() {
    local bin="${DOCKER_BIN:-docker}"
    local name existing
    existing=$("$bin" ps -a --format '{{.Names}}' 2>/dev/null || true)
    for name in "${RETIRED_SERVICES[@]}"; do
        if grep -qxF "$name" <<< "$existing"; then
            "$bin" rm -f "$name" > /dev/null 2>&1 || true
            echo "   Removed retired container ${name}"
        fi
    done
    return 0
}

# Check if a container is running (handles both exact name and hash-prefixed names)
is_container_running() {
    local container_name="$1"
    grep -qE "$(aixcl_container_name_regex "$container_name")" \
        < <("${DOCKER_BIN:-docker}" ps --format "{{.Names}}" 2>/dev/null)
}

# Get the actual engine container name (handles hash-prefixed containers)
get_engine_container() {
    local engine="$1"
    "${DOCKER_BIN:-docker}" ps --format "{{.Names}}" 2>/dev/null \
        | grep -E "$(aixcl_container_name_regex "$engine")" | head -1 || true
}
