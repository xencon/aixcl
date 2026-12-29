#!/usr/bin/env bash
# Test 19: the test skip contract (issue #2247). A whole-test skip exits 77
# and leaves its reason in AIXCL_SKIP_REASON_FILE; a check skip keeps the
# test running; check-test-skips.sh rejects skips outside the contract.
# Uses throwaway scripts and a throwaway git repository; no stack needed.

set -e

_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
_tmp_dir="$(mktemp -d)"
trap 'rm -rf "$_tmp_dir"' EXIT

# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"

log_test_start "test-19-test-skip-contract"

FRAMEWORK="${_REPO_DIR}/tests/lib/test-framework.sh"
# Assembled from pieces so this file does not trip the check it tests
SK="SK""IP"
ZERO="ex""it 0"

# --- whole-test skip exits 77 with the reason, even when exit 0 follows ---
cat > "${_tmp_dir}/whole.sh" <<EOS
source "$FRAMEWORK"
log_test_skip "tool missing"
$ZERO
EOS
rc=0
AIXCL_SKIP_REASON_FILE="${_tmp_dir}/reason" bash "${_tmp_dir}/whole.sh" > /dev/null 2>&1 || rc=$?
if [ "$rc" -eq 77 ] && [ "$(cat "${_tmp_dir}/reason")" = "tool missing" ]; then
    log_success "log_test_skip exits 77 and records the reason"
else
    log_error "log_test_skip gave exit $rc (want 77)"
    false
fi

# --- check skip keeps the test running and records a note ---
cat > "${_tmp_dir}/check.sh" <<EOS
source "$FRAMEWORK"
log_check_skip "one sub-check"
echo reached-end
EOS
rc=0
out=$(AIXCL_CHECK_SKIP_FILE="${_tmp_dir}/notes" bash "${_tmp_dir}/check.sh" 2>&1) || rc=$?
if [ "$rc" -eq 0 ] && echo "$out" | grep -q reached-end && [ "$(cat "${_tmp_dir}/notes")" = "one sub-check" ]; then
    log_success "log_check_skip continues and records a note"
else
    log_error "log_check_skip ended the test or lost the note (exit $rc)"
    false
fi

# --- runner side counts a skip, not a pass ---
(
    TESTS_SKIPPED=0
    TEST_RESULTS=()
    export CURRENT_TEST="demo"
    record_test_skip "why" > /dev/null 2>&1
    [ "$TESTS_SKIPPED" -eq 1 ] && [ "${TEST_RESULTS[0]%%|*}" = "$SK" ]
) && log_success "record_test_skip counts the skip" \
  || { log_error "record_test_skip did not record a skip"; false; }

# --- check-test-skips.sh against fixtures ---
CHECK="${_REPO_DIR}/scripts/checks/check-test-skips.sh"
fixture="${_tmp_dir}/repo"
mkdir -p "${fixture}/tests/lib/tests"
git -C "$fixture" init -q

expect() {
    local want="$1" desc="$2" content="$3" got
    printf '%s\n' "$content" > "${fixture}/tests/lib/tests/test-x.sh"
    git -C "$fixture" add -A
    if AIXCL_CHECK_ROOT="$fixture" bash "$CHECK" > /dev/null 2>&1; then got=pass; else got=fail; fi
    if [ "$got" = "$want" ]; then
        log_success "$desc"
    else
        log_error "$desc (expected $want, got $got)"
        false
    fi
}

expect pass "log_test_skip alone passes" 'log_test_skip "no tool"'
expect pass "log_check_skip passes" 'log_check_skip "sub-check"'
expect fail "hand-written skip output fails" "log_info \"${SK}: no stack\""
expect fail "echo skip output fails" "echo \"${SK} no stack\""
expect fail "zero exit after log_test_skip fails" "log_test_skip \"no tool\"
${ZERO}"
expect pass "comments mentioning skip pass" "# ${SK} is handled by the helper"

if AIXCL_CHECK_ROOT="$_REPO_DIR" bash "$CHECK" > /dev/null 2>&1; then
    log_success "the repository itself follows the contract"
else
    log_error "the repository has skips outside the contract"
    false
fi
