#!/usr/bin/env bash
# Install git hooks for AIXCL development
# Run once after cloning: ./scripts/utils/setup-hooks.sh
#
# One hook system (#2255): the pre-commit framework, configured in
# .pre-commit-config.yaml, installs the commit-time and push-time hooks.
# scripts/hooks/pre-commit is only a fallback for machines without the
# framework (elision guard + shellcheck). The two must not both be installed:
# each writes .git/hooks/pre-commit and would replace the other.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HOOKS_DIR="$(git -C "$REPO_ROOT" rev-parse --git-path hooks)"
case "$HOOKS_DIR" in /*) ;; *) HOOKS_DIR="$REPO_ROOT/$HOOKS_DIR" ;; esac

if command -v pre-commit > /dev/null 2>&1; then
    echo "Installing hooks with the pre-commit framework..."
    (cd "$REPO_ROOT" && pre-commit install)
    echo ""
    echo "Done. Installed hooks in $HOOKS_DIR:"
    for h in pre-commit pre-push; do
        if [ -f "$HOOKS_DIR/$h" ]; then
            echo "  [x] $h"
        else
            echo "  [ ] $h missing -- check default_install_hook_types in .pre-commit-config.yaml"
        fi
    done
    exit 0
fi

echo "pre-commit framework not found -- installing the fallback hook."
echo "For the full hook set: pip install pre-commit && $0"
src="$REPO_ROOT/scripts/hooks/pre-commit"
if [ ! -f "$src" ]; then
    echo "ERROR: Hook source not found: $src" >&2
    exit 1
fi
mkdir -p "$HOOKS_DIR"
cp "$src" "$HOOKS_DIR/pre-commit"
chmod +x "$HOOKS_DIR/pre-commit"
echo "Installed fallback: pre-commit (elision guard + shellcheck only; no push-time hooks)"
