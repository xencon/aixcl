# AIXCL Platform Test Suite

Comprehensive test suite for validating AIXCL CLI commands against a real installation.

## Overview

This test suite executes actual `./aixcl` commands and validates system state changes. It's designed for developers to verify that the README Quick Start workflow works correctly before releasing.

## Design Principles

- **Real Commands**: Execute actual `./aixcl` commands (not mocked)
- **State Validation**: Verify `.env`, containers, and configs after commands
- **Sequential Execution**: Tests run one at a time, stop on first failure
- **Complete Cleanup**: Each test restores system state after running
- **Single Report**: `/tmp/aixcl-test-results.md` is overwritten each run

## Test Structure

```
tests/
+-- run-tests.sh              # Main test runner (report written to /tmp/aixcl-test-results.md)
+-- run-lib-tests.sh          # Library tests only (used by the pre-push hook)
+-- run-security-tests.sh     # Security tests (used by the pre-push hook and ./aixcl test all)
+-- lib/
|   +-- test-framework.sh     # Assertions and utilities
|   +-- state-capture.sh      # State management
|   +-- cleanup.sh            # Cleanup utilities
|   `-- tests/                # Pure shell library unit tests (no stack needed)
|       +-- test-00-lib-functions.sh
|       +-- test-01-profile-services.sh
|       +-- test-02-vault-bootstrap-agents.sh
|       +-- test-03-stack-helpers.sh
|       +-- test-04-setup-podman-permissions.sh
|       +-- test-05-stack-lock.sh
|       +-- test-06-uid-audit.sh
|       +-- test-07-app-parser.sh
|       +-- test-08-cli-review-regressions.sh
|       +-- test-09-test-backups.sh
|       +-- test-10-client-names.sh
|       +-- test-11-wildcard-listeners.sh
|       +-- test-12-profile-containers.sh
|       +-- test-13-stale-containers.sh
|       +-- test-14-no-model-download.sh
|       +-- test-15-release-fork-tags.sh
|       +-- test-16-release-signed-tag.sh
|       +-- test-17-changelog-draft-override.sh
|       +-- test-18-release-notes.sh
|       +-- test-19-test-skip-contract.sh
|       `-- test-20-release-candidates.sh
+-- command-tests/            # Individual CLI command tests (need the stack)
|   +-- test-00-preflight.sh
|   +-- test-01-stack-token-reload.sh
|   +-- test-02-stack-start.sh
|   +-- test-03-stack-status.sh
|   +-- test-04-engine-set-ollama.sh
|   +-- test-05-engine-auto.sh
|   +-- test-06-models-add-ollama.sh
|   +-- test-07-models-list.sh
|   +-- test-08-service-restart.sh
|   +-- test-09-network-bindings.sh
|   +-- test-10-bld-profile.sh
|   `-- test-99-stack-stop.sh
+-- workflow-tests/           # README Quick Start and password resync workflows
|   +-- test-postgres-password-resync.sh
|   `-- test-readme-quickstart.sh
+-- apps/                     # App-layer API tests (skip when the stack is down)
|   `-- test-inference-api.sh
`-- security/                 # Network binding and JSON generation security tests
    `-- test_openwebui_json.sh
```

## Quick Start

```bash
# Run all tests
./tests/run-tests.sh

# Run specific test category
./tests/run-tests.sh --category command
./tests/run-tests.sh --category workflow

# Run specific test
./tests/run-tests.sh --test test-04-engine-set-ollama.sh

# Dry run (show what would execute)
./tests/run-tests.sh --dry-run

# Skip slow tests (model downloads)
./tests/run-tests.sh --quick

# Show help
./tests/run-tests.sh --help
```

## Test Categories

### Command Tests (`command-tests/`)

Validate individual CLI commands:

| Test | Command | Description |
|------|---------|-------------|
| test-00-preflight | `utils check-env` | Environment validation |
| test-01-stack-token-reload | `stack start` | Vault token reload behaviour |
| test-02-stack-start | `stack start --profile sys` | Start full stack |
| test-03-stack-status | `stack status` | Check service status |
| test-04-engine-set-ollama | `engine set ollama` | Set ollama engine |
| test-05-engine-auto | `engine auto` | Auto-detect engine |
| test-06-models-add-ollama | `models add qwen2.5-coder:0.5b` | Add ollama model |
| test-07-models-list | `models list` | List installed models |
| test-08-service-restart | `service restart ollama` | Restart a service |
| test-09-network-bindings | `stack start --profile sys` + `ss` | No AIXCL listener on all interfaces (compared with the listeners present before the stack starts) |
| test-10-bld-profile | `stack start --profile bld` | bld services healthy, no container outside bld created |
| test-99-stack-stop | `stack stop` | Stop all services |

### Workflow Tests (`workflow-tests/`)

Validate complete user workflows:

| Test | Description |
|------|-------------|
| test-postgres-password-resync.sh | Postgres admin password follows the Vault secret across restart and Vault-only reinit (throwaway container, no stack) |
| test-readme-quickstart.sh | README Steps 1-4: Clone -> Start -> Engine -> Model |

## Test Results

After each run, `/tmp/aixcl-test-results.md` is generated with:

- Test summary (passed/failed/skipped counts)
- Detailed results table
- Duration for each test
- Status of each assertion

The file is overwritten on each run and is not committed to the repository.

## State Management

Each test:

1. **Captures state** before running (`.env`, running containers)
2. **Executes commands** and validates assertions
3. **Restores state** after completion (even on failure)

Backups are stored in `tests/.backup/` (gitignored, cleaned up automatically).

## Writing New Tests

### Template

```bash
#!/usr/bin/env bash
# Test XX: Description

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "${SCRIPT_DIR}/tests/lib/test-framework.sh"
source "${SCRIPT_DIR}/tests/lib/state-capture.sh"

log_test_start "test-xx-name"

# Capture state
BACKUP_DIR=$(capture_state "test-xx-name")
export BACKUP_DIR

# Cleanup on exit
cleanup() {
    source "${SCRIPT_DIR}/tests/lib/cleanup.sh"
    restore_state "$BACKUP_DIR"
}
trap cleanup EXIT

# Your test assertions here
assert_command_success "${SCRIPT_DIR}/aixcl command" "Description"
assert_env_equals "VAR_NAME" "expected_value"
assert_container_running "container-name"

log_test_pass "Test completed successfully"
```

### Available Assertions

- `assert_command_success "cmd" "desc"` - Command exits 0
- `assert_command_fail "cmd" "desc"` - Command exits non-zero
- `assert_file_exists "path"` - File exists
- `assert_file_contains "file" "pattern"` - File contains pattern
- `assert_env_equals "VAR" "value"` - Environment variable equals
- `assert_container_running "name"` - Container is running
- `assert_container_healthy "name"` - Container health check passes
- `assert_api_responds "url" [timeout]` - API responds

### Skip Contract

A test runs in a child process, so a skip reaches the runner only as an exit
code. The runner records exit 77 as SKIP and any other non-zero exit as FAIL.

- `log_test_skip "reason"` skips the whole test. It exits 77 itself, so never
  follow it with `exit 0` and never call `log_test_pass` after it.
- `log_check_skip "reason"` skips one check inside a test that keeps running.
  The reason is printed and appended to the test's PASS message in the report.

```bash
if ! command -v jq > /dev/null 2>&1; then
    log_test_skip "jq not installed"
fi
```

Printing `SKIP` text by hand is the same as passing: `./aixcl checks test-skips`
(also run in CI) fails on it.

## Requirements

- Docker and Docker Compose installed
- AIXCL repository cloned and `./aixcl` available
- `bc` (basic calculator) for timing
- `ss` for port checking
- At least 8GB RAM, 10GB disk space
- For model tests: internet connection for downloads

## Troubleshooting

### Tests Fail Immediately

Run pre-flight check:
```bash
./aixcl utils check-env
```

### Port Conflicts

Ensure ports 11434, 5432, 8080, etc. are not in use:
```bash
sudo ss -tulpn | grep -E '11434|5432|8080'
```

### Cleanup After Failed Test

Manual cleanup:
```bash
./aixcl stack stop
docker system prune -f
rm -rf tests/.backup/*
```

### Test Hangs on Model Download

Model downloads can take several minutes. Use `--quick` to skip:
```bash
./tests/run-tests.sh --quick
```

## Notes

- Tests run **sequentially** to avoid conflicts
- First failure stops the entire suite
- Tests are **not** independent: they share one stack. `test-02` starts it,
  later command tests restart or reconfigure it, and `test-99-stack-stop`
  stops it. In `./aixcl test all` the order is the command tests (without
  `test-99-stack-stop`), apps, `test-99-stack-stop`, workflow, lib, then
  security, so the apps tests run against the running stack (#2248)
- Report is Markdown format for easy viewing in GitHub
