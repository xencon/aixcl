---
name: release
description: >
  Guided workflow for cutting an AIXCL release, fronting the aixcl release
  command: retrospective, changelog judgment, tag, announcement, and sync.
  Operator-gated (disable-model-invocation) -- run only when the maintainer
  explicitly asks to cut a release.
compatibility: Agent Skills open standard (any compatible client)
disable-model-invocation: true
metadata:
  category: workflow
  version: "2.6"
---

# Skill: release

## Purpose

Cut an AIXCL release. The mechanics live in `./aixcl release` -- this skill
supplies the judgment steps around them (retrospective content, changelog
editing, announcement) and the order in which everything runs. Merge
decisions belong to the human operator: the agent merges only when the
operator delegates it, and only after `./aixcl checks pr-ready` passes. The
agent may run GPG commits itself only after the signing-key cache check
(see docs/developer/gpg-signed-commits.md, Agents and Automation);
otherwise it hands the commit to the operator.

**Discussion post templates and common mistakes:**
[references/release-templates.md](references/release-templates.md)

## When to Run

When the maintainer asks to cut a release, or when accumulated dev work is
ready to promote to main.

## Versioning Cadence

AIXCL uses sequential patch bumps only: `v1.1.N+1`. Never increment minor or
major versions without explicit maintainer decision. `./aixcl release`
computes versions from upstream tags at runtime -- never assume a version
number from a previous session or document.

## Preconditions

- [ ] `gh` authenticated (`gh auth status`)
- [ ] All PRs intended for this release merged to `dev`, linked issues closed
- [ ] `./aixcl checks all` is green
- [ ] `./aixcl release status` shows a clean starting state

## Steps

### Step 1 -- Orient

```bash
./aixcl release status
```

Shows the latest tag, next version, changelog state, and any in-flight
release or sync PRs. Resolve anything unexpected before continuing.

### Step 2 -- Pre-Release Retrospective (judgment)

Open a dedicated discussion thread and post agent observations before
proceeding. Template and checklist in the reference.

### Step 3 -- Prep

```bash
./aixcl release prep
```

This verifies preconditions, syncs dev from upstream, inserts a changelog
draft under `[Unreleased]`, creates the release issue and branch, and stages
CHANGELOG.md. It stops and prints the next commands.

Then (judgment): review the drafted entry -- write the `### Summary` line,
tighten every bullet, confirm `Closes #N` references. Plain ASCII only. Then
follow the printed commands: `git add CHANGELOG.md`, GPG commit, push, and
create the PR to `main` with `./scripts/utils/create-pr.sh`.

- [ ] CI is green and `./aixcl checks pr-ready` passes on the release PR before it is merged

### Step 4 -- Verify, Candidate, Promote

After the release PR merges to main:

```bash
./aixcl release verify
./aixcl release tag --rc
```

`verify` is the pre-tag gate: signing key ready, clean tree, every
non-merge commit since the last tag present in the changelog entry, CI
green on main, the release merge on main, fork tags matching upstream.
`tag` and `promote` run it themselves and stop on a failure. Read every
finding and fix it while the release can still absorb it; bypass a check
only with `--skip-verify <check>`, which warns and records the bypass on the
release issue.

`tag --rc` pulls upstream main and creates a GPG-signed `vX-rc.N` (`git tag
-s`, signature verified), pushes it to upstream, and waits for the GitHub
prerelease to publish. A candidate never becomes the latest release.
If the signing key is not cached in an agent session, hand the command to
the operator.

Test the candidate (`./aixcl test all`, live checks). A defect goes through
the normal issue, branch and PR flow; merge the fix, then cut the next
candidate. When the newest candidate is accepted:

```bash
./aixcl release promote
```

This creates the signed final `vX` on the exact commit of the newest
candidate and waits for the release to publish. It refuses if main moved
past the candidate. A plain `release tag` is the same final step and is
refused without a candidate on the same commit; `--no-rc` skips the
candidate on purpose, with a warning. Every release tag from v1.1.80 on is
signed, and `release.yml` refuses an unsigned or unverified one. Published
tags are never moved or re-signed (docs/developer/gpg-signed-commits.md,
Release Tags; docs/developer/enforcement-model.md).

### Step 5 -- Announcement (judgment)

Post a release announcement in the Announcements discussion category.
Template in the reference. Cover: the headline change, what users must do
(if anything), anything removed or deprecated, and a link to the release
page and CHANGELOG. Include the agent identification block.

### Step 6 -- Finish

```bash
./aixcl release finish
```

First run creates the sync issue and main-to-dev PR, then stops. After the
sync PR is merged (gate first), run it again: it syncs both fork branches, pushes
any upstream tags the fork lacks (including the new release tag), deletes
release branches, and closes any lingering release/sync issues.

## Verification

- [ ] Release page published at `https://github.com/xencon/aixcl/releases/tag/v1.1.N`
- [ ] The final tag sits on the same commit as the tested candidate
- [ ] `./aixcl release status` shows: tag current, no open release or sync PRs, dev contains main
- [ ] Release and sync issues closed
- [ ] Announcement posted

See the reference for common mistakes to avoid at each step.
