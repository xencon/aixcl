# CONTEXT: scripts/checks/

Validation and lint scripts. Run in CI (GitHub Actions) and locally before
committing. This directory is the pre-commit safety net.

## Contents

| File | Purpose | When to run |
|------|---------|------------|
| `check-ai-elisions.sh` | **CRITICAL.** Detects AI placeholder text and mass deletions in staged diffs. An AI-assisted edit once replaced a 639-line module with a stub -- this script catches that. | Before EVERY commit: `./scripts/checks/check-ai-elisions.sh --staged` |
| `check-agents.sh` | Validates skill file structure (frontmatter, required fields) and AI report naming. | After editing `.claude/skills/`. |
| `check-environment.sh` | Full host prerequisite check (container runtime, Python3-yaml, jq, curl, GPG). | Before first stack start; on new dev machine setup. |
| `check-generated-files.sh` | Verifies gitignored generated files are not tracked in git. | Part of CI; run locally if you added a new generated file. |
| `check-paths.sh` | Validates all relative links in markdown files resolve to real paths. | After adding or moving markdown files. |
| `check-profiles.sh` | Reconciles PROFILE_SERVICES in `config/profiles/*.env` against the enumerations in `docs/architecture/governance/02_profiles.md`. Caught the bld/alertmanager drift on its first run. | After editing a profile env file or 02_profiles.md. |
| `check-action-pins.sh` | Every `uses:` in `.github/workflows/` must be pinned to a 40-char commit SHA with a `# vX.Y.Z` comment. Tags are movable; SHAs are not (#2080). | After adding or editing a workflow. |
| `check-obfuscation.sh` | Shell obfuscation/injection patterns: pipe-to-shell, base64-to-shell, ANSI-C escapes, quote-split expansion, eval without an `eval-waiver:` comment. | After adding shell code or an eval site. |
| `check-client-names.sh` | AI coding client or agent product names in tracked files (CHANGELOG.md exempt). Keeps the repository client-agnostic per AGENTS.md section 3 (#2143). | After editing docs, skills, rules or comments that mention clients. |

## The Elision Guard -- Do Not Skip

`check-ai-elisions.sh --staged` is enforced by the `bash-ci.yml` workflow on
every PR. Skipping it locally means CI catches the error and the session is
wasted. Run it before every commit.

Override for intentional large rewrites only:
```bash
AIXCL_ALLOW_MASS_DELETE=1 ./scripts/checks/check-ai-elisions.sh --staged
```
State the intent explicitly in the commit message when using the override.

## Agent Guidance

**You MAY:**
- Add new validation scripts following the existing pattern
- Extend existing scripts

**You MUST NOT:**
- Remove or weaken `check-ai-elisions.sh` -- it protects the repository from a
  class of AI-specific corruption that is otherwise invisible until production

## Cross-References

- `.github/workflows/bash-ci.yml` -- runs check-ai-elisions and check-paths
- `.github/workflows/documentation-checks.yml` -- runs check-paths, check-generated-files, and check-profiles
- `.github/workflows/security.yml` -- runs ShellCheck, check-obfuscation, and check-action-pins
- `.claude/rules/ci-checks.md` -- full CI workflow summary
