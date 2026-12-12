#!/usr/bin/env bash
# Test 03: Stack Status
# Tests stack status command output and correctness.
# Regression tests for: https://github.com/xencon/aixcl/issues/1377

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"

log_test_start "test-03-stack-status"

# Test: Stack status command reports cleanly and exits 0 in every state.
# A stopped stack previously exited 125: a failing "inspect" of an absent
# container aborted the report under errexit before the bootstrap lines and
# health summary were printed. That was a crash, not a state signal (#2126).
set +e
STATUS_OUTPUT=$("${SCRIPT_DIR}/aixcl" stack status 2>&1)
STATUS_EXIT=$?
set -e

if [ "$STATUS_EXIT" -eq 0 ]; then
    log_test_pass "Stack status command succeeds"
else
    log_test_fail "Stack status command failed (exit $STATUS_EXIT)"
    echo "  Output (last lines):"
    echo "$STATUS_OUTPUT" | tail -5 | sed 's/^/    /'
    exit 1
fi

# Test: The report is complete in every state -- the summary line is the
# last thing status prints, so its presence proves no early abort
if echo "$STATUS_OUTPUT" | grep -qE "^Services: [0-9]+/[0-9]+ healthy"; then
    log_test_pass "Services summary line present"
else
    log_test_fail "Services summary line missing -- status report was cut short"
    exit 1
fi

# Test: If the stack is running, bootstrap containers must show as healthy
# (regression for issue #1377 -- bootstrap containers showed as red despite exit 0)
if echo "$STATUS_OUTPUT" | grep -q "Status: Running"; then
    log_info "Stack is running -- asserting bootstrap container health"

    for bootstrap in \
        "Vault Agent Bootstrap (Postgres)" \
        "Vault Agent Bootstrap (Open WebUI)" \
        "Vault Agent Bootstrap (pgAdmin)" \
        "Vault Agent Bootstrap (Grafana)"; do

        # Each bootstrap line must start with a success indicator (✅ or [x] fallback)
        if echo "$STATUS_OUTPUT" | grep -F "$bootstrap" | grep -qE "^[[:space:]]*(✅|\[x\])"; then
            log_test_pass "Bootstrap healthy: $bootstrap"
        else
            bootstrap_line=$(echo "$STATUS_OUTPUT" | grep -F "$bootstrap" || echo "(not found)")
            log_test_fail "Bootstrap container not showing healthy: $bootstrap -- got: $bootstrap_line"
            exit 1
        fi
    done

    # The complete annotation must be present for at least one bootstrap container
    if echo "$STATUS_OUTPUT" | grep -q "(complete)"; then
        log_test_pass "Bootstrap containers show (complete) annotation"
    else
        log_test_fail "No bootstrap container shows (complete) -- one-shot status not working"
        exit 1
    fi

    # Total healthy count must equal total service count (no red services on a healthy stack)
    healthy_line=$(echo "$STATUS_OUTPUT" | grep -E "^Services: [0-9]+/[0-9]+ healthy")
    healthy_count=$(echo "$healthy_line" | grep -oE "^Services: [0-9]+" | grep -oE "[0-9]+")
    total_count=$(echo "$healthy_line" | grep -oE "/[0-9]+" | tr -d '/')

    if [ "$healthy_count" = "$total_count" ]; then
        log_test_pass "All services healthy: $healthy_count/$total_count"
    else
        log_test_fail "Healthy count mismatch: $healthy_count/$total_count -- some services unhealthy"
        exit 1
    fi

    # Loki must answer a real query, not just /ready: from v1.1.75 the
    # querier could not reach the frontend and every query hung while
    # /ready stayed green (#2178). A label query must return within 5s.
    if echo "$STATUS_OUTPUT" | grep -qE "^[[:space:]]*(✅|\[x\]) Loki"; then
        set +e
        loki_labels=$(curl -sS --max-time 5 http://127.0.0.1:3100/loki/api/v1/labels 2>&1)
        loki_exit=$?
        set -e
        if [ "$loki_exit" -eq 0 ] && echo "$loki_labels" | grep -q '"status":"success"'; then
            log_test_pass "Loki answers queries"
        else
            log_test_fail "Loki label query failed or timed out (curl exit $loki_exit) -- query path broken"
            exit 1
        fi
    fi
else
    log_info "Stack is not running -- skipping running-stack assertions"
fi

log_test_pass "Stack status tests passed"
