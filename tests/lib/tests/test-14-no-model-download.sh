#!/usr/bin/env bash
# Test 14: the stack never downloads a model on its own. Models are added
# only by the user, with ./aixcl models add. Profiles name no model, and
# stack lifecycle code never pulls one. No running stack required.

set -e

_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"

# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"

log_test_start "test-14-no-model-download"

# Profiles do not name a model
for profile_file in "${_REPO_DIR}"/config/profiles/*.env; do
    name="$(basename "$profile_file")"
    if grep -qE '^[[:space:]]*#?[[:space:]]*DEFAULT_MODEL' "$profile_file"; then
        log_error "$name names a default model"
        exit 1
    fi
    log_success "$name names no model"
done

# Stack lifecycle and profile code never pull a model. Comment lines are
# ignored; the pull itself lives only in lib/aixcl/commands/models.sh.
for code_file in lib/aixcl/commands/stack.sh lib/cli/profile.sh; do
    if grep -vE '^[[:space:]]*#' "${_REPO_DIR}/${code_file}" |
        grep -qE 'ollama pull|/api/pull|models add|DEFAULT_MODEL|(^|[;&|[:space:]])add[[:space:]]+"'; then
        log_error "$code_file pulls or selects a model"
        exit 1
    fi
    log_success "$code_file never pulls or selects a model"
done

log_test_pass "No model is downloaded without the user"
