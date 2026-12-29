#!/usr/bin/env bash
# check-test-skips.sh -- every test skip goes through the skip contract (#2247)
#
# A test runs in a child process, so a skip only reaches the runner as exit
# code 77. Use log_test_skip (whole test) or log_check_skip (one check) from
# tests/lib/test-framework.sh. This check fails on the two ways a skip turns
# into a silent pass:
#   - SKIP text printed by hand (log_info "SKIP: ...", echo "SKIP ...")
#   - a log_test_skip call followed by exit 0
#
# Override the scanned repository with AIXCL_CHECK_ROOT (used by
# tests/lib/tests/test-18-check-test-skips.sh).

set -euo pipefail

ROOT="${AIXCL_CHECK_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
cd "$ROOT"

[ -d tests ] || { echo "check-test-skips: no tests/ directory"; exit 0; }

violations=0
while IFS= read -r file; do
    case "$file" in
        tests/lib/test-framework.sh) continue ;;
    esac
    out="$(awk -v f="$file" '
        /^[[:space:]]*#/ { next }
        /(log_[a-z_]+|echo|printf)[^|]*SKIP/ {
            printf "%s:%d: hand-written SKIP output; use log_test_skip or log_check_skip\n", f, NR
        }
        /log_test_skip/ { pending = 3; next }
        pending > 0 {
            if ($0 ~ /^[[:space:]]*exit[[:space:]]+0/) {
                printf "%s:%d: exit 0 after log_test_skip turns the skip into a pass; log_test_skip already exits\n", f, NR
            }
            if ($0 !~ /^[[:space:]]*$/) { pending-- }
        }
    ' "$file")"
    if [ -n "$out" ]; then
        echo "$out"
        violations=$((violations + 1))
    fi
done < <(git ls-files 'tests/*.sh' 'tests/**/*.sh' | sort -u)

if [ "$violations" -gt 0 ]; then
    echo ""
    echo "TEST SKIPS: ${violations} file(s) skip outside the skip contract (tests/README.md)."
    exit 1
fi
echo "Test skips: all go through log_test_skip / log_check_skip"
