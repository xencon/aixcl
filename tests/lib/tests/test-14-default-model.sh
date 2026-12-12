#!/usr/bin/env bash
# Test 14: profile DEFAULT_MODEL and the stack start pull decision (#2210)
# No running stack required -- engine and pull functions are stubbed

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/core/common.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/cli/profile.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/aixcl/commands/stack.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"

log_test_start "test-14-default-model"

# Profile values: sys pulls qwen3.5:4b, bld (used by CI) pulls nothing
# Same contract as the framework asserts: log, and return 1 on mismatch so
# set -e stops the test
assert_equals() {
    if [ "$1" = "$2" ]; then
        log_success "$3"
        return 0
    fi
    log_error "$3 (got '$1', want '$2')"
    return 1
}
assert_equals "$(get_profile_default_model sys)" "qwen3.5:4b" "sys profile default model is qwen3.5:4b"
assert_equals "$(get_profile_default_model bld)" "" "bld profile has no default model"

# Stubs: no engine needed; record pulls in a file
PULLS="$(mktemp)"
trap 'rm -f "$PULLS"' EXIT
get_engine_container() { echo "ollama"; }
INSTALLED=false
is_model_installed() { [ "$INSTALLED" = true ]; }
PULL_OK=true
add() { echo "$1" >> "$PULLS"; [ "$PULL_OK" = true ]; }

# Missing model: pulled once
: > "$PULLS"; INSTALLED=false
out="$(ensure_default_model sys)"
assert_equals "$(cat "$PULLS")" "qwen3.5:4b" "missing default model is pulled"
assert_string_contains "$out" "one-time download" "pull is announced as one-time"

# Installed model: no pull
: > "$PULLS"; INSTALLED=true
ensure_default_model sys >/dev/null
assert_equals "$(cat "$PULLS")" "" "installed default model is not pulled again"

# Profile without a default: no pull
: > "$PULLS"; INSTALLED=false
ensure_default_model bld >/dev/null
assert_equals "$(cat "$PULLS")" "" "profile without DEFAULT_MODEL pulls nothing"

# Opt-out: no pull
: > "$PULLS"
out="$(AIXCL_SKIP_DEFAULT_MODEL=1 ensure_default_model sys)"
assert_equals "$(cat "$PULLS")" "" "AIXCL_SKIP_DEFAULT_MODEL=1 skips the pull"

# Failed pull: warns, start still succeeds
: > "$PULLS"; PULL_OK=false
if out="$(ensure_default_model sys)"; then rc=0; else rc=$?; fi
assert_equals "$rc" "0" "failed pull does not fail start"
assert_string_contains "$out" "./aixcl models add qwen3.5:4b" "failed pull tells the operator how to add it"

log_test_pass "Default model handling verified"
