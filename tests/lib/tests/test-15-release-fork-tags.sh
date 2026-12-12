#!/usr/bin/env bash
# Test 15: release finish pushes missing upstream tags to the fork (#2218)
# No network -- throwaway local bare repositories stand in for both remotes

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/core/common.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/aixcl/commands/release.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"

log_test_start "test-15-release-fork-tags"

# Same contract as the framework asserts: return 1 on mismatch
assert_equals() {
    if [ "$1" = "$2" ]; then
        log_success "$3"
        return 0
    fi
    log_error "$3 (got '$1', want '$2')"
    return 1
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
g() { git -c user.name=t -c user.email=t@example.invalid -c tag.gpgSign=false -c commit.gpgSign=false "$@"; }

g init -q --bare "$WORK/upstream.git"
g init -q --bare "$WORK/fork.git"
g init -q "$WORK/clone"
cd "$WORK/clone"
g remote add upstream "$WORK/upstream.git"
g remote add origin "$WORK/fork.git"
g commit -q --allow-empty -m one
g tag v1.0.1
g commit -q --allow-empty -m two
g tag v1.0.2
g push -q upstream HEAD:refs/heads/main v1.0.1 v1.0.2
g push -q origin HEAD:refs/heads/main v1.0.1
g tag local-only

fork_tags() { git ls-remote --tags --refs origin | awk '{print $2}' | sed 's|refs/tags/||' | sort | tr '\n' ' '; }

out="$(_release_push_tags_to_fork upstream origin)"
assert_string_contains "$out" "Pushed 1 missing tag(s)" "reports the one missing tag"
assert_equals "$(fork_tags)" "v1.0.1 v1.0.2 " "fork gains the missing upstream tag only"
assert_equals "$(git ls-remote --tags --refs origin v1.0.2 | cut -f1)" "$(git rev-parse 'v1.0.2^{commit}')" "pushed tag points at the upstream commit"

out="$(_release_push_tags_to_fork upstream origin)"
assert_string_contains "$out" "Fork tags match upstream" "second run finds nothing to push"

# A broken fork remote warns but never fails release finish
g remote set-url origin "$WORK/missing.git"
if out="$(_release_push_tags_to_fork upstream origin)"; then rc=0; else rc=$?; fi
assert_equals "$rc" "0" "unreachable fork does not fail release finish"
assert_string_contains "$out" "git push origin --tags" "unreachable fork prints the manual command"

log_test_pass "Fork tag push verified"
