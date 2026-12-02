#!/usr/bin/env bash
# State Capture Utility for AIXCL Tests
# Captures system state before tests for restoration

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Backups live OUTSIDE the repository (#2136). Inside the repo they were seen
# by the check-generated-files pre-commit hook, so any commit made during or
# after a test run failed, and each one held a copy of .env in the repo tree.
# AIXCL_TEST_BACKUP_ROOT is the single source for the location; BACKUP_DIR is
# kept as an alias for existing callers.
AIXCL_TEST_BACKUP_ROOT="${AIXCL_TEST_BACKUP_DIR:-${XDG_STATE_HOME:-${HOME}/.local/state}/aixcl/test-backups}"
BACKUP_DIR="$AIXCL_TEST_BACKUP_ROOT"

# Ensure backup directory exists, owner-only: backups contain .env secrets
mkdir -p "$AIXCL_TEST_BACKUP_ROOT"
chmod 700 "$AIXCL_TEST_BACKUP_ROOT"

capture_state() {
    local test_name="$1"
    local timestamp
    timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_subdir="${AIXCL_TEST_BACKUP_ROOT}/${test_name}_${timestamp}"

    mkdir -p "$backup_subdir"

    # Capture .env file
    if [[ -f "${SCRIPT_DIR}/.env" ]]; then
        cp "${SCRIPT_DIR}/.env" "$backup_subdir/.env.backup"
        echo ".env"
    else
        echo "none"
    fi > "$backup_subdir/manifest.txt"

    # Capture running containers
    docker ps --format '{{.Names}}' > "$backup_subdir/containers.backup" 2>/dev/null || true

    # Capture INFERENCE_ENGINE from current .env or fallback
    local current_engine
    current_engine=$(grep "^INFERENCE_ENGINE=" "${SCRIPT_DIR}/.env" 2>/dev/null | cut -d'=' -f2 || echo "ollama")
    echo "$current_engine" > "$backup_subdir/engine.backup"

    echo "$backup_subdir"
}

get_last_backup() {
    local test_name="$1"
    local latest_backup
    latest_backup=$(find "$AIXCL_TEST_BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -name "${test_name}_*" | sort -r | head -1)
    echo "$latest_backup"
}

list_backups() {
    echo "Available backups in $AIXCL_TEST_BACKUP_ROOT:"
    ls -la "$AIXCL_TEST_BACKUP_ROOT" 2>/dev/null || echo "No backups found"
}

cleanup_old_backups() {
    local max_backups="${1:-10}"
    local backup_count
    backup_count=$(find "$AIXCL_TEST_BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | wc -l)

    if [[ $backup_count -gt $max_backups ]]; then
        find "$AIXCL_TEST_BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' | sort -n | head -n -"${max_backups}" | cut -d' ' -f2- | xargs -r -d '\n' rm -rf
    fi
}

export -f capture_state get_last_backup list_backups cleanup_old_backups
export AIXCL_TEST_BACKUP_ROOT BACKUP_DIR SCRIPT_DIR
