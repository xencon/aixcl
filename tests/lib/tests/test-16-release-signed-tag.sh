#!/usr/bin/env bash
# Test 16: release tag creates GPG-signed tags and checks signing first
# No network, no real keyring -- a throwaway GNUPGHOME with a key that has
# no passphrase, and a throwaway repository

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/core/common.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/aixcl/commands/release.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"

log_test_start "test-16-release-signed-tag"

# Same contract as the framework asserts: return 1 on mismatch
assert_equals() {
    if [ "$1" = "$2" ]; then
        log_success "$3"
        return 0
    fi
    log_error "$3 (got '$1', want '$2')"
    return 1
}

if ! command -v gpg > /dev/null 2>&1 || ! command -v gpg-connect-agent > /dev/null 2>&1; then
    log_warning "gpg not installed -- skipping"
    exit 0
fi

WORK="$(mktemp -d)"
export GNUPGHOME="$WORK/gnupg"
mkdir -m 700 "$GNUPGHOME"
cleanup() {
    gpgconf --kill gpg-agent > /dev/null 2>&1 || true
    rm -rf "$WORK"
}
trap cleanup EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

gpg --batch --passphrase '' --quick-gen-key 'AIXCL Test <test@example.invalid>' ed25519 sign never > /dev/null 2>&1
FPR=$(gpg --list-secret-keys --with-colons | awk -F: '/^fpr:/{print $10; exit}')

git init -q "$WORK/repo"
cd "$WORK/repo"
git config user.name "AIXCL Test"
git config user.email test@example.invalid
git config commit.gpgSign false
git commit -q --allow-empty -m one

# 1. No signing key configured: refuse before any side effect
rc=0
_release_signing_ready < /dev/null > /dev/null || rc=$?
assert_equals "$rc" "1" "no signing key configured is refused"

# 2. Unknown signing key without a terminal: refuse
git config user.signingkey 0000000000000000DEADBEEF00000000DEADBEEF
rc=0
_release_signing_ready < /dev/null > /dev/null || rc=$?
assert_equals "$rc" "1" "unknown signing key is refused"

# 3. Signing with an unknown key fails and leaves no tag behind
rc=0
_release_create_signed_tag v1.0.0 > /dev/null || rc=$?
assert_equals "$rc" "1" "signing with an unknown key fails"
assert_equals "$(git tag -l v1.0.0)" "" "failed signing leaves no tag"

# 4. A usable key without a terminal is accepted
git config user.signingkey "$FPR"
rc=0
_release_signing_ready < /dev/null > /dev/null || rc=$?
assert_equals "$rc" "0" "usable signing key is accepted"

# 5. The tag is created signed, annotated, on HEAD, and verifies
out=$(_release_create_signed_tag v1.0.0)
assert_equals "$out" "[x] Tag v1.0.0 created and signed" "signed tag reported"
assert_equals "$(git cat-file -t v1.0.0)" "tag" "tag is annotated"
assert_equals "$(git cat-file -p v1.0.0 | grep -c 'BEGIN PGP SIGNATURE')" "1" "tag carries a PGP signature"
assert_equals "$(git rev-parse 'v1.0.0^{commit}')" "$(git rev-parse HEAD)" "tag points at HEAD"
rc=0
git tag -v v1.0.0 > /dev/null 2>&1 || rc=$?
assert_equals "$rc" "0" "tag signature verifies"

log_success "test-16-release-signed-tag passed"
