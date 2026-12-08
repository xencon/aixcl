#!/usr/bin/env bash
# Test 10: bld Profile
# Starts the bld profile and checks it runs exactly its own services (#2139).
#
# The bld leak in #2126 (finding 17: bld also started vault-agent-openwebui
# and vault-agent-grafana-bootstrap) was found only by a hand-run live check.
# This test fails if any AIXCL container outside bld is created or started
# during the bld start; leftovers from earlier sys runs are not blamed.
# Self-contained: restores .env (and with it the previous profile) and stops
# the stack on exit like test-08.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"
source "${SCRIPT_DIR}/tests/lib/state-capture.sh"

log_test_start "test-10-bld-profile"

BACKUP_DIR=$(capture_state "test-10-bld-profile")
export BACKUP_DIR

cleanup() {
    source "${SCRIPT_DIR}/tests/lib/cleanup.sh"
    restore_state "$BACKUP_DIR"
    cleanup_test_containers
}
trap cleanup EXIT

log_info "Stopping any running stack..."
"${SCRIPT_DIR}/aixcl" stack stop > /dev/null 2>&1 || true
sleep 2

# Anything created or started from here on belongs to this bld start
START_EPOCH=$(date +%s)

assert_command_success "${SCRIPT_DIR}/aixcl stack start --profile bld" "Stack starts with bld profile"

# stack start can return while slower services are still coming up
deadline=$((SECONDS + 300))
until grep -q "All services healthy" < <("${SCRIPT_DIR}/aixcl" stack status 2>&1); do
    if [ "$SECONDS" -ge "$deadline" ]; then
        "${SCRIPT_DIR}/aixcl" stack status 2>&1 | tail -25 | sed 's/^/    /'
        log_test_fail "bld services not all healthy after 5 minutes"
        exit 1
    fi
    sleep 10
done
log_success "All bld services healthy"

if CHECK_OUTPUT=$("${SCRIPT_DIR}/tests/lib/check-profile-containers.sh" bld --since "$START_EPOCH" 2>&1); then
    log_success "$CHECK_OUTPUT"
else
    echo "$CHECK_OUTPUT" | sed 's/^/    /'
    log_test_fail "bld start created containers outside the bld profile"
    exit 1
fi

log_test_pass "bld profile runs exactly its own services"
