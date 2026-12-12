#!/usr/bin/env bash
# Test 17: the release prep changelog draft includes [OVERRIDE] commits (#2235)
# Runs git-cliff with the repository's cliff.toml over a throwaway repository

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/core/common.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"

log_test_start "test-17-changelog-draft-override"

# Same contract as the framework asserts: return 1 on mismatch
assert_equals() {
    if [ "$1" = "$2" ]; then
        log_success "$3"
        return 0
    fi
    log_error "$3 (got '$1', want '$2')"
    return 1
}

if ! command -v git-cliff > /dev/null 2>&1; then
    log_warning "git-cliff not installed -- skipping"
    exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
g() { git -c user.name=t -c user.email=t@example.invalid -c tag.gpgSign=false -c commit.gpgSign=false "$@"; }

g init -q "$WORK/repo"
cd "$WORK/repo"
g commit -q --allow-empty -m "chore: start"
g tag v1.0.0
g commit -q --allow-empty -m "[OVERRIDE] feat: add the override feature"
g commit -q --allow-empty -m "fix: repair the normal path"

draft=$(git-cliff --config "${SCRIPT_DIR}/cliff.toml" --unreleased --tag v1.0.1 2>/dev/null)

assert_equals "$(printf '%s\n' "$draft" | grep -c '^## \[v1.0.1\]')" "1" "draft has the version heading"
assert_equals "$(printf '%s\n' "$draft" | grep -c 'Add the override feature')" "1" "override commit is listed"
assert_equals "$(printf '%s\n' "$draft" | grep -c 'OVERRIDE')" "0" "override prefix is stripped"
added=$(printf '%s\n' "$draft" | awk '/^### /{section=$2} section=="Added" && /override feature/{print "yes"; exit}')
assert_equals "$added" "yes" "override feat lands under Added"
assert_equals "$(printf '%s\n' "$draft" | grep -c 'Repair the normal path')" "1" "normal commit is still listed"

log_success "test-17-changelog-draft-override passed"
