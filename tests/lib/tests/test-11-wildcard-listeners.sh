#!/usr/bin/env bash
# Test 11: list_wildcard_listeners picks out exactly the all-interface
# listeners the network binding check (command test-09, #2137) compares.
# No running stack required: ss is stubbed with fixed output.

set -e

_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"

# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"

log_test_start "test-11-wildcard-listeners"

# Columns as printed by ss -Htuln: Netid State Recv-Q Send-Q Local Peer
ss() {
    cat <<'EOF'
tcp   LISTEN 0 4096 127.0.0.1:11434      0.0.0.0:*
tcp   LISTEN 0 4096 0.0.0.0:3000         0.0.0.0:*
tcp   LISTEN 0 4096 *:9100               *:*
tcp   LISTEN 0 4096 [::]:3100            [::]:*
tcp   LISTEN 0 4096 [::1]:9090           [::]:*
tcp   LISTEN 0 4096 127.0.0.53%lo:53     0.0.0.0:*
udp   UNCONN 0 0    0.0.0.0%eth0:68      0.0.0.0:*
udp   UNCONN 0 0    10.255.255.254:53    0.0.0.0:*
tcp   LISTEN 0 4096 0.0.0.0:3000         0.0.0.0:*
EOF
}

expected="tcp *:9100
tcp 0.0.0.0:3000
tcp [::]:3100
udp 0.0.0.0%eth0:68"

actual=$(list_wildcard_listeners)

if [ "$actual" = "$expected" ]; then
    log_success "Only all-interface listeners are listed, sorted and unique"
else
    log_error "Unexpected listener list"
    echo "  expected:"
    sed 's/^/    /' <<< "$expected"
    echo "  actual:"
    sed 's/^/    /' <<< "$actual"
    exit 1
fi

# Loopback and specific-address listeners never count as exposed
if grep -qE '127\.0\.0\.|\[::1\]|10\.255' <<< "$actual"; then
    log_error "A loopback or specific-address listener was listed"
    exit 1
fi
log_success "Loopback and specific-address listeners are excluded"

log_test_pass "list_wildcard_listeners behaves as the binding check expects"
