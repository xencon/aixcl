#!/usr/bin/env bash
# release-notes.sh -- render GitHub release notes from a CHANGELOG.md entry
# Usage: scripts/utils/release-notes.sh <version> <previous-tag> [changelog]
#
# Format: .github/RELEASE_TEMPLATE.md. Every "### <Section>" heading of the
# version's entry is carried over -- none is dropped (#2255): Upgrade Notes
# first, then the known sections in a fixed order, then any other section
# in the order it appears. Checklist items ("- [x] ...") become "- <check>"
# lines; prose lines inside a section are ignored.
# Exit 1 when the changelog has no entry, or no items, for the version.

set -euo pipefail

VERSION="${1:?usage: release-notes.sh <version> <previous-tag> [changelog]}"
PREV="${2:?usage: release-notes.sh <version> <previous-tag> [changelog]}"
CHANGELOG="${3:-CHANGELOG.md}"

[ -f "$CHANGELOG" ] || { echo "release-notes: $CHANGELOG not found" >&2; exit 1; }

# U+2705 for release pages (documented ASCII exception, formatting.md);
# built with printf so this script stays ASCII and awk-portable
CHECK=$(printf '\342\234\205')
APOS="'"

awk -v VERSION="$VERSION" -v PREV="$PREV" -v CHECK="$CHECK" -v APOS="$APOS" '
  function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
  index($0, "## [" VERSION "]") == 1 { in_entry=1; next }
  index($0, "## [") == 1 && in_entry { in_entry=0 }
  !in_entry { next }

  /^###[ \t]*[^ \t#]/ {
    name=$0; sub(/^###[ \t]*/, "", name); name=trim(name)
    if (name == "Summary") { section=""; in_summary=1; next }
    in_summary=0; section=name
    if (!(name in seen)) { seen[name]=1; order[++nsec]=name }
    next
  }
  $0 == "---" { section=""; in_summary=0; next }

  in_summary && $0 != "" { if (summary == "") summary=$0; next }
  in_summary { next }

  section != "" && $1 == "-" && $2 == "[x]" {
    $1=""; $2=""; item=trim($0)
    gsub(/^\*\*/, "", item); gsub(/\*\*:/, ":", item); gsub(/\*\*$/, "", item)
    gsub(/\(Fixes #/, "(#", item); gsub(/\(fixes #/, "(#", item)
    items[section, ++count[section]]=item
    total++
    next
  }

  function emit(name,   i) {
    if (count[name] == 0 || done[name]) return
    done[name]=1
    print "#### " name
    for (i=1; i<=count[name]; i++) print "- " CHECK " " items[name, i]
    print ""
  }

  END {
    if (total == 0) exit 1
    print "## AIXCL " VERSION
    print ""
    if (summary != "") { print summary; print "" }
    if (count["Upgrade Notes"] > 0) {
      print "### Upgrade Notes"
      print ""
      for (i=1; i<=count["Upgrade Notes"]; i++) print "- " CHECK " " items["Upgrade Notes", i]
      print ""
      done["Upgrade Notes"]=1
    }
    print "### What" APOS "s New in " VERSION
    print ""
    split("Security Added Changed Fixed Removed", known, " ")
    for (k=1; k<=5; k++) emit(known[k])
    emit("Documentation")
    for (s=1; s<=nsec; s++) emit(order[s])
    print "### Resources"
    print "- [Getting Started](README.md)"
    print "- [Development Workflow](docs/developer/development-workflow.md)"
    print "- [Changelog](CHANGELOG.md)"
    print ""
    print "---"
    print ""
    print "**Full Changelog**: [" PREV "..." VERSION "](../../compare/" PREV "..." VERSION ")"
  }
' "$CHANGELOG"
