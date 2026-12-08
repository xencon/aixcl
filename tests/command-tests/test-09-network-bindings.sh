#!/usr/bin/env bash
# Test 09: Network Bindings
# With the stack up, no AIXCL service may listen on all interfaces (#2135).
#
# The test stops the stack, records the all-interface listeners that exist
# without it (they belong to the host), starts the sys profile and fails on
# any all-interface listener that is new (#2137). There is deliberately no
# port list: the #2135 exposures were built-in 0.0.0.0 defaults that no
# compose setting named, so only a before/after comparison catches that
# class. Self-contained like the other start/stop tests: earlier tests stop
# the stack on exit, so nothing carries over.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"
source "${SCRIPT_DIR}/tests/lib/state-capture.sh"

log_test_start "test-09-network-bindings"

BACKUP_DIR=$(capture_state "test-09-network-bindings")
export BACKUP_DIR
BASELINE=$(mktemp)

cleanup() {
    rm -f "$BASELINE"
    source "${SCRIPT_DIR}/tests/lib/cleanup.sh"
    restore_state "$BACKUP_DIR"
    cleanup_test_containers
}
trap cleanup EXIT

# Baseline: with the stack stopped, any all-interface listener is the host's
log_info "Stopping the stack to record the host's own listeners..."
"${SCRIPT_DIR}/aixcl" stack stop > /dev/null 2>&1 || true
sleep 2
list_wildcard_listeners > "$BASELINE"
log_info "All-interface listeners with the stack stopped: $(grep -c . "$BASELINE" || true)"

assert_command_success "${SCRIPT_DIR}/aixcl stack start --profile sys" "Stack starts with sys profile"

# stack start can return while slower services are still coming up, and a
# listener only exists once its service is serving: wait for all healthy.
deadline=$((SECONDS + 300))
until grep -q "All services healthy" < <("${SCRIPT_DIR}/aixcl" stack status 2>&1); do
    if [ "$SECONDS" -ge "$deadline" ]; then
        log_test_fail "Services not all healthy after 5 minutes -- cannot judge bindings"
        exit 1
    fi
    sleep 10
done
log_success "All services healthy"

CURRENT=$(list_wildcard_listeners)
NEW_LISTENERS=$(LC_ALL=C comm -13 "$BASELINE" <(sed '/^$/d' <<< "$CURRENT"))
log_info "All-interface listeners with the stack up: $(grep -c . <<< "$CURRENT" || true)"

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
