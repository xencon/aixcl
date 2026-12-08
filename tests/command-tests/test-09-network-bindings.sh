#!/usr/bin/env bash
# Test 09: Network Bindings
# With the stack up, no AIXCL service may listen on all interfaces (#2135).
#
# test-02 records the all-interface listeners that exist with the stack
# stopped. Any all-interface listener that is new now came from the stack
# and fails the test (#2137). There is deliberately no port list: the #2135
# exposures were built-in 0.0.0.0 defaults that no compose setting named,
# so only a before/after comparison catches that class. A profile service
# that is not listening at all is caught by test-03, which requires every
# service to be healthy.
#
# Must run while the stack is up, after test-02 and before test-99.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"

log_test_start "test-09-network-bindings"

if [ ! -f "$AIXCL_TEST_LISTENER_BASELINE" ]; then
    log_test_fail "No listener baseline at $AIXCL_TEST_LISTENER_BASELINE -- run the suite through tests/run-tests.sh so test-02 records it"
    exit 1
fi

# The check proves nothing against a stopped stack, so that is a failure,
# not a skip.
STATUS_OUTPUT=$("${SCRIPT_DIR}/aixcl" stack status 2>&1 || true)
if ! grep -q "Status: Running" <<< "$STATUS_OUTPUT"; then
    log_test_fail "Stack is not running -- the binding check needs the stack up"
    exit 1
fi

CURRENT=$(list_wildcard_listeners)
NEW_LISTENERS=$(LC_ALL=C comm -13 "$AIXCL_TEST_LISTENER_BASELINE" <(sed '/^$/d' <<< "$CURRENT"))

log_info "All-interface listeners: $(grep -c . "$AIXCL_TEST_LISTENER_BASELINE" || true) before stack start, $(grep -c . <<< "$CURRENT" || true) now"

if [ -n "$NEW_LISTENERS" ]; then
    log_test_fail "AIXCL stack opened listener(s) on all interfaces:"
    while read -r proto addr; do
        port="${addr##*:}"
        echo "    $proto $addr"
        # Owner details where visible (rootless containers may hide them)
        ss -Htulnp 2>/dev/null | awk -v p=":${port}" '$5 ~ p"$" {print "      " $0}'
    done <<< "$NEW_LISTENERS"
    echo "  Bind each listener to 127.0.0.1 in services/docker-compose.yml or its config file"
    exit 1
fi

log_test_pass "No AIXCL listener on all interfaces"
