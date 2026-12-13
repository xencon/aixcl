---
name: AIXCL Release Notes Template
description: Canonical source of truth for GitHub release formatting
version: 3.2
---

<!--
  ASCII exception (intentional): the U+2705 green checkmarks below are the
  documented release-notes exception in .claude/rules/formatting.md --
  GitHub release pages do not render "- [x]" checkboxes interactively.
  Do not add any other non-ASCII characters to this file.
-->

## AIXCL vX.Y.Z

One-line summary describing this release.

### Breaking Changes

- ✅ Change that breaks existing use (only when the entry has any)

### Upgrade Notes

- ✅ Action users must take after upgrading (only when the entry has any)

### What's New in vX.Y.Z

#### Security
- ✅ Description of security change (#issue-number)

#### Added
- ✅ Description of added feature or capability (#issue-number)

#### Changed
- ✅ Description of change or enhancement (#issue-number)

#### Fixed
- ✅ Description of bug fix (#issue-number)

#### Removed
- ✅ Description of removed feature or file (#issue-number)

#### Documentation
- ✅ Description of documentation change (#issue-number)

### Resources
- [Getting Started](README.md)
- [Development Workflow](docs/developer/development-workflow.md)
- [Changelog](CHANGELOG.md)

---

**Full Changelog**: [vPREVIOUS...vX.Y.Z](../../compare/vPREVIOUS...vX.Y.Z)

<!--
  Rendered by scripts/utils/release-notes.sh (called from release.yml).
  Every "### <Section>" of the CHANGELOG entry is carried: Breaking Changes,
  Upgrade Notes and Migration Guide first, then Security, Added, Changed,
  Fixed, Removed, Documentation, then any other section in the order it
  appears. Process sections (Related Issues, Verification, Contributors,
  Deferred) stay in the CHANGELOG. Items are the top-level bullets, ticked
  or plain; unticked items are left out. Empty sections are omitted. The
  summary is the "### Summary" paragraph without a "Release vX.Y.Z --"
  prefix. Every release page is rendered this way.
-->
