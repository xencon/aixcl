#!/usr/bin/env bash
# pgAdmin utility functions

# Get script directory (repo root)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Path of the generated pgAdmin server list (bind-mounted into pgadmin)
_pgadmin_config_path() {
    echo "${SCRIPT_DIR}/pgadmin-servers.json"
}

# Remove the generated pgAdmin server list. It may be owned by the pgadmin
# container's mapped UID, so try from inside the rootless user namespace
# first (#1922). Always addressed by absolute path, never relative to the
# caller's working directory (#2126). Returns 0 if a file was removed.
remove_pgadmin_config() {
    local cfg
    cfg="$(_pgadmin_config_path)"
    [ -e "$cfg" ] || return 1
    if [ -d "$cfg" ]; then
        rmdir "$cfg" 2>/dev/null || true
    fi
    if [ "${DOCKER_BIN:-}" = "podman" ] || command -v podman >/dev/null 2>&1; then
        podman unshare rm -f "$cfg" 2>/dev/null || true
    fi
    rm -f "$cfg" 2>/dev/null || true
    [ ! -e "$cfg" ]
}

# Hand the server list to the pgadmin container's UID:GID without widening
# its mode. Podman (rootless): chown from inside the user namespace so the
# container-relative IDs map correctly. Docker: container IDs are host IDs,
# which an unprivileged host user cannot chown to directly, so a one-shot
# root helper with no network does it.
_pgadmin_chown_config() {
    local cfg="$1" uid="$2" gid="$3"
    if [ "${DOCKER_BIN:-}" = "docker" ] || ! command -v podman >/dev/null 2>&1; then
        docker run --rm --network none --user 0:0 \
            -v "${cfg}:/cfg" docker.io/library/alpine:3.24.1 \
            chown "${uid}:${gid}" /cfg >/dev/null 2>&1
    else
        podman unshare chown "${uid}:${gid}" "$cfg" 2>/dev/null
    fi
}

# Generate pgAdmin configuration
generate_pgadmin_config() {
    echo "Generating pgAdmin server configuration..."

    # Note: With Vault integration, credentials are dynamic
    # pgAdmin will need to use static bootstrap credentials or Vault-generated credentials
    local pgadmin_uid="${PGADMIN_USER_ID:-5050}"
    local pgadmin_gid="${PGADMIN_GROUP_ID:-5050}"
    local cfg
    cfg="$(_pgadmin_config_path)"

    # Remove old file if it exists (may have wrong permissions from container)
    remove_pgadmin_config || true

    # Build the JSON with a real serializer so a username or password
    # containing quotes or backslashes cannot corrupt the document (#2126).
    # Values travel via the environment, never argv. umask 077 means the
    # file is never group/other readable, not even briefly.
    if ! ( umask 077
           PG_USER="${POSTGRES_USER:-admin}" PG_PASS="${POSTGRES_PASSWORD:-}" python3 -c '
import json, os, sys
json.dump({"Servers": {"1": {
    "Group": "Servers",
    "Name": "AIXCL",
    "Host": "localhost",
    "Port": 5432,
    "MaintenanceDB": "postgres",
    "Username": os.environ["PG_USER"],
    "Password": os.environ["PG_PASS"],
    "SSLMode": "prefer",
    "Favorite": True,
}}}, sys.stdout, indent=2)
print()
' > "$cfg" ); then
        echo "ERROR: Could not write ${cfg}"
        rm -f "$cfg"
        return 1
    fi
    chmod 600 "$cfg"

    # The file is bind-mounted into the pgadmin container, which runs as a
    # non-root UID (5050 by default). Keep it 600 and hand ownership to that
    # UID rather than widening the mode: a 644 fallback previously left a
    # live PostgreSQL password world-readable on the host (#1922, #1997).
    if _pgadmin_chown_config "$cfg" "$pgadmin_uid" "$pgadmin_gid"; then
        echo "${ICON_SUCCESS:-[x]} Generated pgadmin-servers.json, restricted to the pgadmin container's UID (600)"
    else
        # Fail closed, not open: leave the file 600 and host-owned. pgAdmin
        # will not auto-import the server list (add it manually in the UI),
        # but the password never becomes readable by other host users.
        echo "ERROR: Could not hand pgadmin-servers.json to the pgadmin container's UID."
        echo "  Leaving the file at 600, host-owned -- pgAdmin will NOT auto-import its server list."
        echo "  Add the connection manually in the pgAdmin UI, or fix the container runtime setup"
        echo "  (see scripts/utils/setup-podman-rootless.sh) and restart pgadmin to retry."
        return 1
    fi
    echo "   Note: With Vault enabled, use dynamic credentials from './aixcl vault credentials'"
}
