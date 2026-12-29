# CI Checks and Compliance

## Pre-Commit Checklist
Before committing any changes, verify locally:

### Diff Verification (ALWAYS, especially after AI-assisted edits)
- Review the staged diff before every commit: `git diff --cached --stat`
- A large net deletion in a file that is NOT being deleted is a stop-and-inspect
  signal: open the file and confirm the removed content was meant to go
- Never commit placeholder text standing in for preserved content
  ("rest of the file unchanged", "existing code here", and similar) --
  that means the edit truncated the file
- Mechanical check (also enforced by CI on every PR):
  `./scripts/checks/check-ai-elisions.sh --staged`
- Intentional large rewrites: re-run with `AIXCL_ALLOW_MASS_DELETE=1`
  and state the intent in the commit message

### Shell Scripts
- Run ShellCheck: `shellcheck --severity=warning --exclude=SC1091 <file.sh>`
- Run syntax check: `bash -n <file.sh>`
- Common failures: SC2034 (unused variables), SC2120 (function args), SC2086 (unquoted variables)

### Markdown Files
- No non-ASCII punctuation: no smart quotes, em dashes (--), en dashes (-), ellipsis (...), non-breaking spaces
- Use plain ASCII equivalents: `--` for dashes, `...` for ellipsis, straight quotes
- No CRLF line endings (use LF only)
- No broken relative links (`./` or `../` paths must resolve)

### YAML Files
- Run: `yamllint -c .yamllint.yml <file.yml>`
- Line length limit: 160 characters

### Docker Compose Files
- Run: `docker compose -f services/docker-compose.yml config > /dev/null`

## PR Requirements (ALL must be set at creation time)
```bash
gh pr create \
  --title "<description> (#<number>)" \
  --body-file /tmp/pr-body.md \
  --assignee <username> \
  --label "component:<name>"
```
- Title: ends with `(#<number>)`, no colons
- Assignee: required, set at creation (not after)
- Label: at least one `component:*` label, set at creation (not after)
- NEVER use two-step creation -- webhook fires on `opened` event, labels/assignee must be present
- Body references: one issue/PR reference per list item -- no comma-packing (enforced by CI: `validate-pr-body-references` job in `pr-validation.yml`)
- Check locally before pushing: `echo "$BODY" | bash scripts/checks/check-pr-references.sh`

## Issue Authoring (same rules, checked later)

Issue bodies are held to the same reference style as PR bodies -- the
`pr-ready` merge gate validates them, so a violation written at issue
creation surfaces as a merge blocker weeks later. Author to the rules
up front:

- One issue/PR reference per list item; slash-packed pairs (`#1/#2`)
  count as comma-packing
- Checkboxes that can only become true AFTER the PR merges (tag pushed,
  branches synced, release published) must carry a `(post-merge)` suffix
  -- the gate reports those as informational instead of blocking
- Use `./scripts/utils/create-issue.sh "[TASK] Title" task <labels> <assignee> <body-file>`
  for custom bodies -- it runs the reference check before creation

## CI Workflows Summary

All 12 workflows:

| Workflow | Trigger | Key Checks |
|----------|---------|------------|
| pr-validation.yml | PR open/edit | Title format (Dependabot exempt), assignee, component label, body reference style |
| bash-ci.yml | PR + push | check-env, CRLF, ASCII markdown, check-ai-elisions |
| quick-tests.yml | PR to main/dev + push to dev (.sh, tests, workflow files) | Security tests, bash -n, ./aixcl help, library unit tests |
| security.yml | PR + push | ShellCheck (warning+, no SC1091), dependency review, gitleaks, shell obfuscation patterns, Action SHA pins |
| documentation-checks.yml | PR + push | check-paths.sh, check-agents.sh, check-client-names.sh, check-test-skips.sh, check-generated-files.sh, check-profiles.sh, promtool check rules and rule unit tests (alerts.yml, alerts.test.yml), yamllint, compose validate |
| codeql.yml | PR + push | GitHub Actions workflow security (actions language only) |
| integration-tests.yml | PR + push (main/dev) | Compose validation, engine and stack configuration tests |
| core-containers.yml | PR touching services, service scripts or config (main/dev) + manual dispatch | Starts the bld profile through the real CLI with a throwaway GPG key; checks all services healthy, no container outside bld, Vault unsealed, PostgreSQL login, Ollama API (no model loaded), Loki answers a label query |
| dependency-review.yml | PR to main/dev | GitHub dependency review action |
| commit-signature-check.yml | Push to main/dev | GPG signature presence (reporting only, non-blocking) |
| close-linked-issues.yml | Push to dev (xencon/aixcl only) | Closes issues linked from the body of the merged PR that produced the push |
| release.yml | Tag push (v*) + manual dispatch | Builds and publishes the GitHub release (xencon/aixcl only; skipped on forks) |

## Running Checks Locally
```bash
# Full pre-PR check (paths, skill frontmatter, elisions, generated files,
# ASCII, image and action pins, profile reconciliation, obfuscation,
# client product names, yamllint, compose validation, environment)
./aixcl checks all

# Shellcheck sweep (not part of checks all -- run before shell changes)
shellcheck --severity=warning --exclude=SC1091 $(find . -name "*.sh" -not -path "./.git/*")

# Individual checks
./aixcl checks paths        # or: agents, elisions, generated, ascii, pins, action-pins, profiles, obfuscation, client-names, test-skips, yaml, compose, env
./aixcl checks pr-refs <body-file>
./aixcl checks pr-ready <pr-number>
```

## Merge Gate (MANDATORY before any PR merge)

Before merging a PR -- including when the human says "merge it" -- run:

```bash
./aixcl checks pr-ready <pr-number>
```

It validates the PR and its linked issue in one pass: title formats, assignee,
label taxonomy (exact case), zero unticked checkboxes on both bodies, body
reference style, and all CI checks green. Merge only on exit 0. If a checkbox
is legitimately unmet, resolve or surface it -- never merge past the gate.

Exception: an unticked box whose text contains `(post-merge)` is reported
as informational, not blocking. `./aixcl release prep` stamps this marker
on release-lifecycle deliverables (tag pushed, release published, dev
synced) that can only become true after the release PR merges. Tick each
one as its step completes.
