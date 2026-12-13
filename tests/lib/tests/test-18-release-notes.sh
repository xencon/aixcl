#!/usr/bin/env bash
# Test 18: release notes carry every CHANGELOG section (#2255)
# Renders a throwaway changelog with scripts/utils/release-notes.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/core/common.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"

log_test_start "test-18-release-notes"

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
NOTES="${SCRIPT_DIR}/scripts/utils/release-notes.sh"

cat > "$WORK/CHANGELOG.md" << 'EOF'
# Changelog

## [Unreleased]

## [v2.0.1] - 2026-01-02

### Summary

Release v2.0.1 -- second release.

### Fixed

- [x] **Fix one**: repaired (Fixes #11)

### Upgrade Notes

- [x] **Do this**: run the command.

### Security

- [x] **Signed**: tags are signed.

### Documentation

- [x] **Docs**: guide added.

### Configuration

- [x] **Later**: a custom section.
- [ ] **Unticked**: not carried.

### Breaking Changes

- **Renamed**: plain bullet, older format.
  - nested detail, not carried

### Related Issues

- Fixes #11

### Verification

- [x] process only

### Added

- [x] **New thing**: added.

## [v2.0.0] - 2026-01-01

### Fixed

- [x] **Old fix**: belongs to the previous entry.
EOF

out=$(bash "$NOTES" v2.0.1 v2.0.0 "$WORK/CHANGELOG.md")
heads=$(printf '%s\n' "$out" | grep -E '^#{2,4} ' | tr '\n' '|')

assert_equals "$heads" "## AIXCL v2.0.1|### Breaking Changes|### Upgrade Notes|### What's New in v2.0.1|#### Security|#### Added|#### Fixed|#### Documentation|#### Configuration|### Resources|" "content sections carried in order; process sections left out"
assert_equals "$(printf '%s\n' "$out" | grep -cx 'Second release.')" "1" "summary carried without the Release prefix"
assert_equals "$(printf '%s\n' "$out" | grep -c 'Fix one: repaired (#11)')" "1" "bold stripped and Fixes normalised"
assert_equals "$(printf '%s\n' "$out" | grep -c 'Unticked')" "0" "unticked items left out"
assert_equals "$(printf '%s\n' "$out" | grep -c 'Renamed: plain bullet')" "1" "plain bullets carried"
assert_equals "$(printf '%s\n' "$out" | grep -cE 'nested detail|process only|Fixes #11')" "0" "nested bullets and process sections left out"
assert_equals "$(printf '%s\n' "$out" | grep -c 'Old fix')" "0" "other entries left out"
assert_equals "$(printf '%s\n' "$out" | grep -c 'compare/v2.0.0...v2.0.1')" "1" "full changelog link"
assert_equals "$(LC_ALL=C grep -c $'^- \xe2\x9c\x85 ' <<< "$out")" "7" "items rendered with the release check mark"

first=$(bash "$NOTES" v2.0.0 "" "$WORK/CHANGELOG.md")
assert_equals "$(printf '%s\n' "$first" | grep -c 'tree/v2.0.0')" "1" "first release footer links the tree"
assert_equals "$(printf '%s\n' "$first" | grep -c 'Old fix')" "1" "last entry in the file is rendered"

rc=0
bash "$NOTES" v9.9.9 v2.0.1 "$WORK/CHANGELOG.md" > /dev/null 2>&1 || rc=$?
assert_equals "$rc" "1" "missing version exits 1"

log_success "test-18-release-notes passed"
