# Release and Governance Enforcement Model

A practice with no check behind it is advice, not enforcement. This document
records, for each release and governance practice, where it is enforced, what
is switched on today, and what is documented only until more contributors
join.

AIXCL has a single maintainer today. Controls that would block the only
developer (mandatory reviewers, a second approver for overrides, release
manager roles) stay documented until they are needed. Everything else is
implemented now, with a bypass the maintainer controls.

## Enforcement Layers

In order of authority. A higher layer cannot be bypassed from a lower one.

| Layer | What it is | Who can bypass |
|-------|------------|----------------|
| 1. Server side | GitHub rulesets, required status checks, `release.yml` | Repository admin only |
| 2. The `./aixcl` tool | `release verify`, `release tag`, `release promote`, `checks`, `test` | Named flags that warn and record the bypass |
| 3. Local git hooks | `.pre-commit-config.yaml` hooks | `--no-verify` is forbidden by policy (AGENTS.md) |
| 4. Skills and rules | `.claude/skills/`, `.claude/rules/`, AGENTS.md | Advice to agents; backed by the layers above |

Prefer the highest layer that can enforce the practice. A skill that says
"never move a tag" is advice; a tag ruleset that rejects the move is
enforcement.

## Practices

| Practice | Enforcement point | Now (single maintainer) | At scale (documented only) | Bypass | Ticket |
|----------|-------------------|-------------------------|----------------------------|--------|--------|
| Release tags are GPG-signed | `release.yml` verifies the tag with the GitHub API; `release verify` checks the signing key first | Active from v1.1.80 on; older tags exempt | Same | Publish by hand as admin in an emergency | #2244 |
| Published tags never move | Tag ruleset on `v*` | Active; admin can bypass for a documented exception | Empty bypass list; fixes ship as a new candidate or version | Admin bypass | #2245 |
| Branch commits are signed | `required_signatures` on the `main` and `dev` rulesets | Active; admin bypass | Empty bypass list | Admin bypass | #2246 |
| CI is green before merge | `required_status_checks` on the rulesets; `./aixcl checks pr-ready` locally | Active; admin bypass | Required pull request reviews with CODEOWNERS approval and a reviewer other than the author | Admin bypass | #2246 |
| The changelog covers every change | `release verify` changelog check (commits since the last tag against the entry) | Stops `tag --rc` and `promote` | A bypass needs a recorded reason that a second maintainer acknowledges | `--skip-verify changelog` | #2243 |
| A release is tested before it is final | Release candidate flow: `tag --rc`, test, `promote` | A final tag needs a candidate on the same commit | `release.yml` refuses a final tag with no matching candidate; promotion only by a maintainer after the full suite passes on the candidate commit | `tag --no-rc` | #2242 |
| Tests that skip say so | Skip contract: exit 77 is SKIP; `./aixcl checks test-skips` in CI | Active | Same | None | #2247 |
| Tests exercise what they claim | Suite order keeps the stack up for the apps suite | Active | Same | None | #2248 |

## Tag Immutability

A published release tag is never deleted, moved or re-signed: git does not
replace an existing tag on fetch, so clones that already hold it would keep
the old copy. A fix ships as a new candidate or a new version.

One exception is on record. On 2026-12-12 the v1.1.80 tags were deleted and
re-created, a deliberate one-time decision made before candidates and the
tag ruleset existed. It is the reason the candidate flow below exists, and it
does not set a precedent.

## Release Candidate Lifecycle

A test build and the final release must never share a tag, because a fix
found while testing would mean moving a published tag. Candidates are
disposable; the final tag never moves.

1. Merge the release PR to `main` (`./aixcl release prep` starts it).
2. `./aixcl release tag --rc` creates a signed `vX-rc.N` on `main` and
   publishes it as a GitHub prerelease. A candidate never becomes the
   latest release and never counts as the current version.
3. Test the candidate: `./aixcl test all` and any live checks.
4. A defect found in testing is fixed through the normal issue, branch and
   PR flow. Merge it, then cut the next candidate (`vX-rc.N+1`). Old
   candidates stay as they are.
5. `./aixcl release promote` creates the signed final `vX` on the exact
   commit of the newest candidate and publishes it. It refuses if `main`
   moved past that candidate.
6. `./aixcl release finish` syncs `dev` and the fork.

`./aixcl release tag` without `--rc` is the same final step as `promote`:
it is refused unless a candidate exists on the same commit. `--no-rc` skips
the candidate, prints a warning and records the bypass on the release issue.

## The Verify Gate

`./aixcl release verify` runs before any tag, and `prep`, `tag` and
`promote` all call it. It names each failing check and stops. Checks:

| Check | Passes when |
|-------|-------------|
| `signing` | A signing key is configured and, with no terminal, its passphrase is cached |
| `clean-tree` | The working tree has no uncommitted changes |
| `changelog` | Every non-merge commit since the last final tag appears in the changelog entry, by subject or by issue or PR number |
| `ci` | Every check run on the `main` head commit succeeded or was skipped |
| `main-merge` | `main` carries the release changelog entry |
| `fork-tags` | The fork has every upstream tag |

`prep` runs only `signing`, `clean-tree` and `fork-tags`: the release merge
does not exist yet. A named check can be bypassed with
`--skip-verify <check>`. The command prints a warning and records the
bypass as a comment on the release issue.

## Server-Side Settings

These are applied once per repository by an admin. They are recorded here
so they can be reproduced and audited. The commands change shared
repository settings; read each ruleset first, and roll out on `dev` before
`main`.

### Tag ruleset (#2245)

Protects `v*` tags from deletion and update. The bypass list holds the
admin only, the same actor the `main` ruleset uses.

```bash
gh api -X POST repos/xencon/aixcl/rulesets --input - <<'JSON'
{
  "name": "release-tags",
  "target": "tag",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["refs/tags/v*"], "exclude": [] } },
  "bypass_actors": [ { "actor_id": null, "actor_type": "OrganizationAdmin", "bypass_mode": "always" } ],
  "rules": [ { "type": "deletion" }, { "type": "update" } ]
}
JSON
```

Verify on a throwaway pattern first: change the include to
`refs/tags/ruleset-test-*`, push and try to delete a tag as a non-bypass
actor, then switch the pattern to `refs/tags/v*`. Confirm that
`./aixcl release tag --rc` still works afterward (creating a tag is not
blocked).

### Signed commits and required checks (#2246)

Add `required_signatures` and `required_status_checks` to the existing
`dev` and `main` rulesets. Use only jobs that run on every pull request: a
workflow with a `paths:` filter (`quick-tests.yml`, `core-containers.yml`)
never reports on a PR that misses its paths, so a required job from it would
block that PR forever.

Jobs that run on every pull request:

| Workflow | Jobs |
|----------|------|
| `bash-ci.yml` | `check-env`, `check-line-endings`, `check-ascii-markdown`, `check-ai-elisions` |
| `documentation-checks.yml` | `check-paths`, `check-agents`, `check-client-names`, `check-test-skips`, `check-generated-files`, `check-profiles`, `check-markdown-links`, `check-yaml-syntax`, `check-prometheus-rules`, `validate-compose-files` |
| `integration-tests.yml` | `compose-validation` |
| `pr-validation.yml` | `validate-pr-title`, `validate-pr-assignee`, `validate-pr-labels`, `validate-pr-body-references` |
| `security.yml` | `shellcheck`, `gitleaks`, `obfuscation`, `action-pins` |

Procedure, per ruleset (replace `<id>` with `15780587` for `dev`, then
`3475492` for `main`):

```bash
gh api repos/xencon/aixcl/rulesets/<id> \
  | jq '{name, target, enforcement, conditions, bypass_actors, rules}' > /tmp/ruleset.json
jq '.rules += [
  {"type": "required_signatures"},
  {"type": "required_status_checks", "parameters": {
     "strict_required_status_checks_policy": false,
     "required_status_checks": [
       {"context": "check-env"}, {"context": "check-line-endings"},
       {"context": "check-ascii-markdown"}, {"context": "check-ai-elisions"}
     ]}}
]' /tmp/ruleset.json > /tmp/ruleset-new.json
gh api -X PUT repos/xencon/aixcl/rulesets/<id> --input /tmp/ruleset-new.json
```

Extend the `required_status_checks` list with the remaining jobs from the
table (the `context` is the job `name:` when it has one, otherwise the job
id). Before turning on `required_signatures` for `main`, confirm that
GitHub-made merge commits and Dependabot commits are signed and pass.

At scale, add required pull request reviews with CODEOWNERS approval and a
reviewer other than the author, and empty the bypass list.

## At-Scale Switch-On Checklist

Work through this when a second contributor joins. Each item changes a
setting that is documented above but left off for a single maintainer.

- [ ] Empty the bypass list on the tag ruleset and on the `main` and `dev` rulesets
- [ ] Add required pull request reviews with CODEOWNERS approval and a reviewer other than the author
- [ ] Make `release.yml` refuse a final tag that has no matching candidate
- [ ] Restrict `release promote` to maintainers, after the full suite passes on the candidate commit with the result recorded on the release issue
- [ ] Require a recorded reason, acknowledged by a second maintainer, for every `--skip-verify` and `--no-rc`
