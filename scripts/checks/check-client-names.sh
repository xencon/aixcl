#!/usr/bin/env bash
# check-client-names.sh -- keep the repository client-agnostic (#2143)
#
# AIXCL is client-agnostic above the OpenAI-compatible API layer (AGENTS.md
# section 3): docs, governance, skills, rules and tools describe interfaces
# (MCP, OpenAI-compatible API), never AI coding client or agent products.
# This check fails on product names in tracked text files.
#
# Allowed by design:
#   - The file and folder names a client needs to load the project
#     (CLAUDE.md, .claude/) -- paths, not product names, so not matched.
#   - CHANGELOG.md -- release history stays as written.
#   - This script -- it necessarily holds the pattern list.
#
# Matching is case-sensitive on whole words, so ordinary words such as a
# database "cursor" do not trip it. Override the scanned repository with
# AIXCL_CHECK_ROOT (used by tests/lib/tests/test-10-client-names.sh).

set -euo pipefail

SELF="scripts/checks/check-client-names.sh"
ROOT="${AIXCL_CHECK_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
cd "$ROOT"

# Product names, matched case-sensitively as whole words
PRODUCTS='Claude Code|Cursor|Copilot|Codex|Kimi|Aider|Cline|Windsurf|Gemini CLI|Roo Code|Continue\.dev'
# Names matched case-insensitively (written as a pattern, not the name)
PRODUCTS_ANYCASE='open-?code'

excludes=(":!CHANGELOG.md" ":!${SELF}")

hits="$(
    {
        git grep -I -n -w -E "$PRODUCTS" -- . "${excludes[@]}" || true
        git grep -I -n -w -i -E "$PRODUCTS_ANYCASE" -- . "${excludes[@]}" || true
    } | sort -u
)"

if [ -n "$hits" ]; then
    echo "CLIENT NAMES: AI coding client or agent product names found."
    echo "Describe the interface instead (\"an AI coding client\", \"MCP-compatible\","
    echo "\"OpenAI-API-compatible\"). See AGENTS.md section 3."
    echo ""
    echo "$hits"
    exit 1
fi

echo "OK: no AI coding client or agent product names in tracked files"
