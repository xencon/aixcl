#!/usr/bin/env bash
# Test 20: release candidates and the pre-tag verify gate (#2242, #2243)
# No network, no gh, no signing -- throwaway local repositories and stubbed
# checks stand in for the real remotes.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/core/common.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/aixcl/commands/release.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"

log_test_start "test-20-release-candidates"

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
g tag v1.1.5
g commit -q --allow-empty -m two
c2=$(g rev-parse HEAD)
g tag v1.1.6-rc.2
g tag v1.1.6-rc.10
g tag v1.1.6-rc.1 HEAD~1

# 1. Candidates never count as a version; they sort numerically
assert_equals "$(_release_final_tags | tr '\n' ' ')" "v1.1.5 " "final tags exclude candidates"
assert_equals "$(_release_rc_tags v1.1.6 | tr '\n' ' ')" "v1.1.6-rc.1 v1.1.6-rc.2 v1.1.6-rc.10 " "candidates sort rc.1 rc.2 rc.10"
assert_equals "$(_release_rc_tags v1.1.7)" "" "no candidates for another version"

# 2. Candidate lookup by commit
assert_equals "$(_release_rc_on_commit v1.1.6 "$c2")" "v1.1.6-rc.10" "newest candidate on a commit wins"
rc=0
_release_rc_on_commit v1.1.6 "0000000000000000000000000000000000000000" > /dev/null || rc=$?
assert_equals "$rc" "1" "no candidate on an unrelated commit"

# 3. Skip parsing
_release_parse_skips tag --rc --skip-verify ci --skip-verify fork-tags
assert_equals "${RELEASE_SKIPS[*]}" "ci fork-tags" "named bypasses are collected"
assert_equals "${RELEASE_ARGS[*]}" "tag --rc" "other arguments are kept"
rc=0
_release_parse_skips --skip-verify bogus > /dev/null || rc=$?
assert_equals "$rc" "1" "an unknown check name is refused"
rc=0
_release_parse_skips --skip-verify > /dev/null || rc=$?
assert_equals "$rc" "1" "--skip-verify without a name is refused"

# 4. Changelog coverage against git log
export RELEASE_NEXT=v1.1.6
g commit -q --allow-empty -m "feat: covered by subject" -m "no refs"
g commit -q --allow-empty -m "fix: covered by ref (#42)"
g commit -q --allow-empty -m "fix: missing entirely (#99)"
g commit -q --allow-empty -m "chore: bump vendor/tool from 1.0 to 1.1 in /services"
g commit -q --allow-empty -m "chore: update changelog for v1.1.6"
cat > "$WORK/CHANGELOG.md" <<'EOC'
## [Unreleased]

## [v1.1.6] - 2026-01-01

- feat: covered by subject
- Bump vendor/tool from 1.0 to 1.1 in /services
- Something else. Closes #42.

## [v1.1.5] - 2025-12-01

- old entry mentions #99
EOC
gaps=$(_release_changelog_gaps "v1.1.5..HEAD" "$WORK/CHANGELOG.md")
assert_equals "$(printf '%s\n' "$gaps" | wc -l | tr -d ' ')" "2" "gaps lists exactly the uncovered commits (the bare one and the missing fix)"
printf '%s\n' "$gaps" | grep -q "missing entirely" && log_success "the uncovered commit is named" \
    || { log_error "uncovered commit not named"; false; }
printf '%s\n' "$gaps" | grep -q "covered by" && { log_error "covered commits reported as gaps"; false; } \
    || log_success "covered commits are not reported"
printf '%s\n' "$gaps" | grep -q "update changelog" && { log_error "changelog commit reported"; false; } \
    || log_success "the changelog commit is exempt"

# 5. Clean tree and fork tags checks
rc=0
_release_verify_clean_tree > /dev/null || rc=$?
assert_equals "$rc" "0" "clean tree passes"
touch dirty.txt
rc=0
_release_verify_clean_tree > /dev/null || rc=$?
assert_equals "$rc" "1" "untracked file fails the clean tree check"
rm -f dirty.txt

g push -q upstream v1.1.5
rc=0
_release_verify_fork_tags > /dev/null || rc=$?
assert_equals "$rc" "1" "an upstream tag missing on the fork fails"
g push -q origin v1.1.5
rc=0
_release_verify_fork_tags > /dev/null || rc=$?
assert_equals "$rc" "0" "matching fork tags pass"

# 6. The gate stops on a failure and a named bypass lets it through (stubbed checks)
stub_checks() {
    _release_verify_signing() { return 0; }
    _release_verify_clean_tree() { return 0; }
    _release_verify_changelog() { return 0; }
    _release_verify_ci() { echo "CI red"; return 1; }
    _release_verify_main_merge() { return 0; }
    _release_verify_fork_tags() { return 0; }
}
stub_checks
RECORDED=""
_release_record_bypass() { RECORDED="$1"; }

rc=0
_release_verify tag > "$WORK/out" 2>&1 || rc=$?
assert_equals "$rc" "1" "a failing check stops the gate"
grep -q "ci: CI red" "$WORK/out" && log_success "the failing check is named with its reason" \
    || { log_error "failure not named"; false; }

rc=0
_release_verify tag ci > "$WORK/out" 2>&1 || rc=$?
assert_equals "$rc" "0" "a named bypass lets the gate pass"
assert_equals "$RECORDED" "ci" "the bypass is recorded"
grep -q "bypassed" "$WORK/out" && log_success "the bypass prints a warning" \
    || { log_error "no bypass warning"; false; }

rc=0
_release_verify prep > /dev/null 2>&1 || rc=$?
assert_equals "$rc" "0" "the prep phase skips the checks that need a merged release"

# 7. The hints name the candidate flow, never a bare "release tag" (#2292)
if grep -nE 'release tag"?$' "${SCRIPT_DIR}/lib/aixcl/commands/release.sh" | grep -E 'echo' > "$WORK/bare"; then
    log_error "a release hint names a bare 'release tag'"
    cat "$WORK/bare"
    false
fi
log_success "release hints name the candidate flow"
