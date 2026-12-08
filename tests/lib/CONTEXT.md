# CONTEXT: tests/lib/

Shared test framework sourced by every test in the suite, plus the pure
shell unit tests under `tests/lib/tests/`. Run everything through
`./aixcl test <suite>` (fronts `tests/run-tests.sh`).

## Contents

| File | Purpose |
|------|---------|
| `test-framework.sh` | Assertions (`assert_*`), logging (`log_test_*`), result tracking, report generation, and `list_wildcard_listeners` for the network binding check. Must be sourced at the top of every test. |
| `state-capture.sh` | `capture_state` -- snapshots `.env`, running containers and the engine into `$AIXCL_TEST_BACKUP_ROOT/<name>_<timestamp>/` before a test mutates them. |
| `check-profile-containers.sh` | `<profile> [--since <epoch>]`: exits 1 if any AIXCL container outside the profile exists (optionally only those created or started since a time). Used by command test test-10 and the Core Containers CI job. |
| `cleanup.sh` | `restore_state` (deletes the backup after a successful restore), container/model cleanup between tests, port-release polling. |
| `tests/test-*.sh` | Unit tests for `lib/` shell functions -- no running stack required. |

## Key Constraints

- Tests write reports to `/tmp/aixcl-test-results.md`, never into the repo.
- State backups live OUTSIDE the repo, in
  `${XDG_STATE_HOME:-~/.local/state}/aixcl/test-backups/` (mode 700;
  override with `AIXCL_TEST_BACKUP_DIR`). They hold `.env` copies, and in
  the repo they blocked the pre-commit hook (#2136). A successful restore
  deletes its backup; one is kept only when a restore fails. Never point
  the backup location back inside the repo.
- `capture_state` names must match the calling test's filename -- when a
  test is renamed, update both `log_test_start` and `capture_state` labels.
- `test-framework.sh` overwrites `SCRIPT_DIR` when sourced; callers that
  need their own value must save and restore it.
- Sequential execution is assumed: tests share the stack and port 11434.

## Agent Guidance

**You MAY:**
- Add assertions to `test-framework.sh` (export them at the bottom)
- Add unit tests under `tests/lib/tests/` following the numbered convention

**You MUST NOT:**
- Write test output into the repository tree
- Remove the state capture/restore pattern from stack-mutating tests

## Cross-References

- `tests/run-tests.sh` -- discovery and sequential runner (via `./aixcl test`)
- `tests/command-tests/CONTEXT.md` -- ordered integration tests
- `tests/README.md` -- suite overview and writing guide
