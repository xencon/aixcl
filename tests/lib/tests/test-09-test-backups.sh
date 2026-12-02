#!/usr/bin/env bash
# Test 09: test state backups live outside the repo and clean up after
# themselves (issue #2136). No running stack required: a temporary backup
# root and a temporary fake repo are used, so the real .env is never touched.

set -e

_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
_tmp_dir="$(mktemp -d)"
trap 'chmod -R u+rwx "$_tmp_dir" 2>/dev/null; rm -rf "$_tmp_dir"' EXIT

export AIXCL_TEST_BACKUP_DIR="${_tmp_dir}/root"
export AIXCL_BIN=/bin/true
docker() { :; }
export -f docker

# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/state-capture.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/cleanup.sh"

log_test_start "test-09-test-backups"

check() {
    # check <description> <command...>: pass if the command succeeds
    local desc="$1"
    shift
    if "$@"; then
        log_success "$desc"
    else
        log_error "$desc"
        false
    fi
}

# Point the helpers at a fake repo so restore_state writes there
fake_repo="${_tmp_dir}/repo"
mkdir -p "$fake_repo"
# shellcheck disable=SC2034  # read by the sourced capture/restore helpers
SCRIPT_DIR="$fake_repo"
printf 'PROFILE=sys\n' > "${fake_repo}/.env"
chmod 600 "${fake_repo}/.env"

check "backup root is the configured location, outside the repo" \
    [ "$AIXCL_TEST_BACKUP_ROOT" = "${_tmp_dir}/root" ]
check "backup root is owner-only (700)" \
    [ "$(stat -c %a "$AIXCL_TEST_BACKUP_ROOT")" = "700" ]

backup="$(capture_state test-x)"
check "capture_state writes under the backup root" \
    [ "$(dirname "$backup")" = "$AIXCL_TEST_BACKUP_ROOT" ]
check "nothing is written to tests/.backup in the repo" \
    [ ! -e "${_REPO_DIR}/tests/.backup/test-x_"* ]

printf 'PROFILE=bld\n' > "${fake_repo}/.env"
restore_state "$backup" > /dev/null 2>&1
check "restore_state restores .env" \
    grep -qx 'PROFILE=sys' "${fake_repo}/.env"
check "a successful restore deletes its backup" \
    [ ! -e "$backup" ]
check "the backup root itself survives" \
    [ -d "$AIXCL_TEST_BACKUP_ROOT" ]

backup2="$(capture_state test-y)"
chmod 400 "${fake_repo}/.env"   # read-only: the .env copy must fail
rc=0
restore_state "$backup2" > /dev/null 2>&1 || rc=$?
chmod 600 "${fake_repo}/.env"
check "a failed restore returns non-zero" [ "$rc" -ne 0 ]
check "a failed restore keeps its backup for recovery" [ -d "$backup2" ]

mkdir -p "${_tmp_dir}/outside"
restore_state "${_tmp_dir}/outside" > /dev/null 2>&1 || true
check "restore_state never deletes outside the backup root" \
    [ -d "${_tmp_dir}/outside" ]

for i in 1 2 3 4; do mkdir -p "${AIXCL_TEST_BACKUP_ROOT}/old_${i}"; done
cleanup_old_backups 2
check "pruning never removes the backup root" [ -d "$AIXCL_TEST_BACKUP_ROOT" ]
check "pruning keeps the newest N backups" \
    [ "$(find "$AIXCL_TEST_BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | wc -l)" -eq 2 ]

log_test_pass "Test backups stay outside the repo and clean up after themselves"
