#!/usr/bin/env bash
# Test 13: aixcl_stale_containers / aixcl_remove_stale_containers find and
# remove AIXCL containers left exited (e.g. after a WSL shutdown) and Podman
# storage-only orphans, never touch running or unrelated containers, and
# report a failed removal instead of hiding it (#2161). No running stack
# required: DOCKER_BIN points at a stub engine whose state lives in files.

set -e

_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
_tmp_dir="$(mktemp -d)"
trap 'rm -rf "$_tmp_dir"' EXIT

# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/core/common.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/core/docker_utils.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"

log_test_start "test-13-stale-containers"

# Stub engine state, one name per line:
#   running   -- shown by ps
#   exited    -- shown by ps -a only
#   storage   -- shown by ps -a --external only (Podman storage orphans)
#   stuck     -- names rm refuses to remove
export STUB_DIR="${_tmp_dir}/state"
mkdir -p "$STUB_DIR"
: > "${STUB_DIR}/deps"
mkdir -p "${_tmp_dir}/bin"
cat > "${_tmp_dir}/bin/podman" <<'EOF'
#!/usr/bin/env bash
s="$STUB_DIR"
case "$1" in
    ps)
        if [[ " $* " == *" --external "* ]]; then
            cat "$s/running" "$s/exited" "$s/storage"
        elif [[ " $* " == *" -a "* ]]; then
            cat "$s/running" "$s/exited"
        else
            cat "$s/running"
        fi
        ;;
    rm)
        name="${!#}"
        grep -qxF "$name" "$s/stuck" && exit 1
        # Refuse while a container that depends on this one still exists,
        # as Podman does for compose depends_on ("dependent:dependency")
        while IFS=: read -r dependent dependency; do
            [ "$dependency" = "$name" ] || continue
            cat "$s/running" "$s/exited" | grep -qxF "$dependent" && exit 1
        done < "$s/deps"
        if [ "$2" = "--storage" ]; then f=storage; else f=exited; fi
        grep -vxF "$name" "$s/$f" > "$s/tmp" || true
        mv "$s/tmp" "$s/$f"
        # rm -f also removes a running container
        if [ "$2" = "-f" ]; then
            grep -vxF "$name" "$s/running" > "$s/tmp" || true
            mv "$s/tmp" "$s/running"
        fi
        ;;
esac
EOF
chmod +x "${_tmp_dir}/bin/podman"
cp "${_tmp_dir}/bin/podman" "${_tmp_dir}/bin/docker"

set_state() {
    # set_state <running> <exited> <storage> <stuck> (space-separated names)
    local f v
    for f in running exited storage stuck; do
        v="$1"; shift
        tr ' ' '\n' <<< "$v" | sed '/^$/d' > "${STUB_DIR}/${f}"
    done
}

expect_eq() {
    # expect_eq <description> <expected> <actual>
    if [ "$2" = "$3" ]; then
        log_success "$1"
    else
        log_error "$1"
        echo "    expected: $(tr '\n' ' ' <<< "$2")"
        echo "    actual:   $(tr '\n' ' ' <<< "$3")"
        exit 1
    fi
}

export DOCKER_BIN="${_tmp_dir}/bin/podman"

# WSL-shutdown shape: everything exited, plus unrelated containers
set_state "my-postgres" "vault postgres vault-agent-grafana-bootstrap unrelated" "" ""
expect_eq "Exited AIXCL containers are stale; unrelated ones are not" \
    "$(printf '%s\n' postgres vault vault-agent-grafana-bootstrap)" "$(aixcl_stale_containers)"

aixcl_remove_stale_containers > "${_tmp_dir}/out"
expect_eq "Removal leaves only unrelated containers" \
    "$(printf '%s\n' unrelated)" "$(cat "${STUB_DIR}/exited")"
expect_eq "Running unrelated container untouched" "my-postgres" "$(cat "${STUB_DIR}/running")"
grep -q "Removed leftover container vault-agent-grafana-bootstrap" "${_tmp_dir}/out" \
    && log_success "Each removal is reported" \
    || { log_error "Removal not reported"; exit 1; }

# Dependency order (the live #2161 failure): with compose depends_on,
# alphabetical removal hits postgres before postgres-exporter and vault
# before its agents; passes must still remove everything
printf '%s\n' postgres-exporter:postgres postgres:vault-agent-postgres-bootstrap \
    vault-agent-postgres-bootstrap:vault vault-agent-grafana-bootstrap:vault > "${STUB_DIR}/deps"
set_state "" "postgres postgres-exporter vault vault-agent-grafana-bootstrap vault-agent-postgres-bootstrap" "" ""
rc=0
aixcl_remove_stale_containers > "${_tmp_dir}/out" 2>&1 || rc=$?
expect_eq "Dependent containers: all removed in passes" "0:" "${rc}:$(cat "${STUB_DIR}/exited")"
grep -q "Error" "${_tmp_dir}/out" \
    && { log_error "Transient dependency failure reported as an error"; exit 1; } \
    || log_success "No error reported for an order-only failure"

# A dependency held by a RUNNING container cannot be removed: reported
set_state "postgres-exporter" "postgres" "" ""
rc=0
aixcl_remove_stale_containers > "${_tmp_dir}/out" 2>&1 || rc=$?
expect_eq "Dependency held by a running container: returns 1" "1" "$rc"
: > "${STUB_DIR}/deps"

# Partial stack: running AIXCL containers are never stale
set_state "ollama vault" "postgres" "" ""
expect_eq "Running AIXCL containers are not stale" "postgres" "$(aixcl_stale_containers)"

# Podman storage-only orphan (the #2161 "name already in use" case)
set_state "" "" "vault-agent-grafana-bootstrap other-orphan" ""
expect_eq "Podman storage orphan listed with storage: prefix" \
    "storage:vault-agent-grafana-bootstrap" "$(aixcl_stale_containers)"
aixcl_remove_stale_containers > /dev/null
expect_eq "Storage orphan removed with rm --storage; foreign orphan kept" \
    "other-orphan" "$(cat "${STUB_DIR}/storage")"

# A storage orphan that rm --storage cannot remove is reported, not hidden
set_state "" "" "vault" "vault"
rc=0
aixcl_remove_stale_containers > "${_tmp_dir}/out" 2>&1 || rc=$?
expect_eq "Failed storage removal returns 1" "1" "$rc"

# Docker has no storage layer to query
export DOCKER_BIN="${_tmp_dir}/bin/docker"
set_state "" "grafana" "vault" ""
expect_eq "Docker: only ps -a containers, no storage lookup" "grafana" "$(aixcl_stale_containers)"
export DOCKER_BIN="${_tmp_dir}/bin/podman"

# A removal that fails is reported and returns non-zero
set_state "" "vault postgres" "" "vault"
rc=0
aixcl_remove_stale_containers > "${_tmp_dir}/out" 2>&1 || rc=$?
expect_eq "Failed removal returns 1" "1" "$rc"
grep -q "could not remove leftover container vault" "${_tmp_dir}/out" \
    && log_success "Failed removal names the container" \
    || { log_error "Failed removal not named"; exit 1; }
expect_eq "Other stale containers still removed" "vault" "$(cat "${STUB_DIR}/exited")"

# Retired services (RETIRED_SERVICES): removed whether running or exited,
# so an upgrade leaves no orphan; current services are never touched
: > "${STUB_DIR}/deps"
set_state "ollama vault vault-agent-postgres" "vault-agent-openwebui" "" ""
out=$(aixcl_remove_retired_containers)
expect_eq "Retired containers removed, running and exited" \
    "ollama vault|" "$(tr '\n' ' ' < "${STUB_DIR}/running" | sed 's/ $//')|$(cat "${STUB_DIR}/exited")"
expect_eq "Each retired removal is reported" "2" "$(grep -c 'Removed retired container' <<< "$out")"
set_state "ollama vault" "" "" ""
expect_eq "No retired containers: no output" "" "$(aixcl_remove_retired_containers)"

# Nothing stale: no output, success
set_state "ollama" "" "" ""
rc=0
out=$(aixcl_remove_stale_containers) || rc=$?
expect_eq "Clean state: success, no output" "0:" "${rc}:${out}"

log_test_pass "Stale AIXCL containers are found, removed and failures reported"
