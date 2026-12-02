#!/usr/bin/env bash
# Test 10: check-client-names.sh keeps the repository client-agnostic
# (issue #2143). Runs the check against a throwaway git repository, so no
# running stack and no repository files are touched. Product names are
# assembled from pieces so this file itself stays clean.

set -e

_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
_tmp_dir="$(mktemp -d)"
trap 'rm -rf "$_tmp_dir"' EXIT

# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"

log_test_start "test-10-client-names"

CHECK="${_REPO_DIR}/scripts/checks/check-client-names.sh"
fixture="${_tmp_dir}/repo"
mkdir -p "$fixture"
git -C "$fixture" init -q

run_check() {
    AIXCL_CHECK_ROOT="$fixture" bash "$CHECK" > /dev/null 2>&1
}

# expect <pass|fail> <description> <file> <content>
expect() {
    local want="$1" desc="$2" file="$3" content="$4"
    printf '%s\n' "$content" > "${fixture}/${file}"
    git -C "$fixture" add -A
    if run_check; then got=pass; else got=fail; fi
    if [ "$got" = "$want" ]; then
        log_success "$desc"
    else
        log_error "$desc (expected $want, got $got)"
        false
    fi
    git -C "$fixture" rm -q --cached "$file"
    rm -f "${fixture}/${file}"
}

product_a="Cur""sor"
product_b="Claude"" Code"
product_c="Open""Code"

expect pass "neutral wording passes" doc.md \
    "Any OpenAI-API-compatible or MCP-compatible tool works."
expect fail "a capitalized product name fails" doc.md \
    "Clients such as ${product_a} connect to the API."
expect fail "a two-word product name fails" doc.md \
    "Tested with ${product_b}."
expect fail "a case-insensitive name fails in any case" notes.md \
    "see ${product_c,,}.json"
expect pass "an ordinary lowercase word does not trip it" query.sh \
    "# open a ${product_a,,} over the result set"
expect pass "CHANGELOG.md history is exempt" CHANGELOG.md \
    "- Removed ${product_c} configuration"
expect pass "client config paths are not product names" README.md \
    "Rules live in .claude/rules/ and CLAUDE.md imports AGENTS.md."

if AIXCL_CHECK_ROOT="$_REPO_DIR" bash "$CHECK" > /dev/null 2>&1; then
    log_success "the repository itself is clean"
else
    log_error "the repository itself names client products"
    false
fi
