# CONTEXT: scripts/hooks/

Fallback git hook for machines without the `pre-commit` framework (see
`docs/developer/pre-commit-setup.md`). The canonical hooks come from the
framework (`.pre-commit-config.yaml`), installed by
`scripts/utils/setup-hooks.sh`; this directory's hook is installed only
when the framework is absent. Never install both: each writes
`.git/hooks/pre-commit` and replaces the other.

## Contents

| File | Purpose |
|------|---------|
| `pre-commit` | Fallback only: elision guard (`check-ai-elisions.sh --staged`) and shellcheck (`--severity=warning --exclude=SC1091`, mirroring CI) on staged shell scripts; skips shellcheck gracefully when it is not installed. The framework config runs both of these plus the rest of the commit-time and push-time hooks |

## Key Facts

- Hooks run BEFORE GPG signing. If a commit fails and GPG never prompted,
  a hook failed -- it is not a signing problem.
- The separate `pre-commit` framework (`.pre-commit-config.yaml`) may
  auto-fix files (e.g. trailing whitespace); fixes land in the worktree,
  not the index. Re-stage with `git add` and retry the commit.
- Never bypass a failing hook with `--no-verify` -- fix the finding; CI
  runs the same checks and will fail anyway.

## Agent Guidance

**You MAY:**
- Keep hook settings mirroring CI exactly (same shellcheck flags)
- Add hooks that mirror an existing CI check

**You MUST NOT:**
- Add a hook check that CI does not enforce (local-only failures confuse contributors)
- Weaken severity or add exclusions that diverge from `security.yml`

## Cross-References

- `docs/developer/pre-commit-setup.md` -- installation guide
- `.claude/rules/ci-checks.md` -- the pre-commit checklist agents follow
- `.github/workflows/security.yml` -- CI shellcheck settings this hook mirrors
