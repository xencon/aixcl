#!/usr/bin/env bash
# Test 07: app manifest parser quoting (issue #2126)
# No running stack required -- parses throwaway manifests in a temp dir.
#
# Regression: manifest values must be applied as inert data. A value
# containing shell metacharacters (quotes, $, backticks, ;) must round-trip
# unchanged and must never execute.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
_REPO_DIR="$SCRIPT_DIR"
# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/core/app_parser.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"
SCRIPT_DIR="$_REPO_DIR"

log_test_start "test-07-app-parser"

if ! _app_has_yaml_parser; then
    log_test_skip "python3-yaml not installed"
    exit 0
fi

_tmp_dir="$(mktemp -d)"
trap 'rm -rf "$_tmp_dir"' EXIT
_marker="${_tmp_dir}/marker"

# Every metacharacter class that could escape a naive quoting scheme.
# The marker file must never be created.
cat > "${_tmp_dir}/app.yaml" << EOF
app:
  name: demo
  version: "1.0"
  description: "x'; touch ${_marker}; '"
  title: "it's fine"
  note: "\$(touch ${_marker}) and \`touch ${_marker}\`"
  empty: ""
services:
  - name: web
    image: "docker.io/library/nginx:1.27"
EOF

set +e
_app_load_manifest_from_path "${_tmp_dir}/app.yaml" > "${_tmp_dir}/out" 2>&1
load_exit=$?
set -e

[ "$load_exit" -eq 0 ] \
    && log_success "manifest with shell metacharacters loads" \
    || { log_error "manifest load failed (exit $load_exit): $(cat "${_tmp_dir}/out")"; false; }

[ ! -e "$_marker" ] \
    && log_success "no manifest value was executed" \
    || { log_error "manifest value was executed as shell code"; false; }

expected_desc="x'; touch ${_marker}; '"
[ "${APP_DESCRIPTION:-}" = "$expected_desc" ] \
    && log_success "single-quoted value round-trips unchanged" \
    || { log_error "APP_DESCRIPTION mismatch: [${APP_DESCRIPTION:-}]"; false; }

expected_note="\$(touch ${_marker}) and \`touch ${_marker}\`"
[ "${APP_NOTE:-}" = "$expected_note" ] \
    && log_success "command-substitution text round-trips unchanged" \
    || { log_error "APP_NOTE mismatch: [${APP_NOTE:-}]"; false; }

[ "${APP_TITLE:-}" = "it's fine" ] && [ "${APP_NAME:-}" = "demo" ] && [ "${APP_SERVICE_0_NAME:-}" = "web" ] \
    && log_success "plain values and list entries still load" \
    || { log_error "plain values wrong: name=[${APP_NAME:-}] svc=[${APP_SERVICE_0_NAME:-}]"; false; }

[ "$(_app_service_count)" = "1" ] \
    && log_success "service count is 1" \
    || { log_error "service count wrong: $(_app_service_count)"; false; }

log_test_pass "App manifest parser treats values as data"
