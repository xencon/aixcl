#!/usr/bin/env bash
# Color and icon output functions for AIXCL

# Color codes (only if output is a terminal). Errors go to stderr, so
# their color is decided by whether stderr is a terminal (#2126).
# RED is part of this file's interface for scripts that source it.
# shellcheck disable=SC2034
if [ -t 1 ]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    NC='\033[0m' # No Color
else
    RED=''
    GREEN=''
    YELLOW=''
    BLUE=''
    NC=''
fi
if [ -t 2 ]; then
    ERR_RED='\033[0;31m'
    ERR_NC='\033[0m'
else
    ERR_RED=''
    ERR_NC=''
fi

# Icons: Unicode on UTF-8 terminals, ASCII fallback everywhere else so
# non-UTF-8 terminals and logs degrade cleanly (.claude/rules/formatting.md).
# AIXCL_ASCII=1 forces the fallback.
case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
    *UTF-8*|*utf-8*|*UTF8*|*utf8*) _aixcl_utf8=1 ;;
    *) _aixcl_utf8=0 ;;
esac
if [ "$_aixcl_utf8" = "1" ] && [ "${AIXCL_ASCII:-0}" != "1" ]; then
    ICON_SUCCESS="✅"
    ICON_ERROR="❌"
    ICON_WARNING="⚠️"
    ICON_INFO="ℹ️"
    ICON_SKIP="○"
else
    ICON_SUCCESS="[x]"
    ICON_ERROR="[ ]"
    ICON_WARNING="[!]"
    ICON_INFO="[i]"
    ICON_SKIP="[-]"
fi
unset _aixcl_utf8

# Print colored success message
print_success() {
    echo -e "${GREEN}${ICON_SUCCESS}${NC} $1"
}

# Print colored error message
print_error() {
    echo -e "${ERR_RED}${ICON_ERROR}${ERR_NC} $1" >&2
}

# Print colored warning message
print_warning() {
    echo -e "${YELLOW}${ICON_WARNING}${NC} $1"
}

# Print colored info message
print_info() {
    echo -e "${BLUE}${ICON_INFO}${NC} $1"
}

# Print skip message (check not applicable or not run)
print_skip() {
    echo -e "${YELLOW}${ICON_SKIP}${NC} $1"
}
