#!/usr/bin/env bash
# Fail if any AIXCL container that does not belong to a profile exists (#2139).
#
# Usage: tests/lib/check-profile-containers.sh <profile> [--since <epoch>]
#
# Only AIXCL containers are judged: a container counts as AIXCL when its name
# is a service of any profile or a retired AIXCL container, so unrelated containers on the host are
# ignored. Stopped containers count too, because the one-shot Vault bootstrap
# agents exit after running. With --since, only containers started at or
# after that Unix time count, so leftovers from an earlier run of another
# profile (stack stop can leave exited containers) are not blamed on this
# start. Used by command test test-10 and by the Core Containers CI job.
# Exit 0 = only the profile's containers, 1 = extra containers, 2 = usage.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "${REPO_DIR}/lib/cli/profile.sh"
# shellcheck source=/dev/null
source "${REPO_DIR}/lib/core/common.sh"

usage() {
    echo "Usage: $0 <profile> [--since <epoch>]   (profile: ${VALID_PROFILES[*]})" >&2
    exit 2
}

profile="${1:-}"
since=""
is_valid_profile "$profile" || usage
if [ $# -gt 1 ]; then
    [ "$2" = "--since" ] && [[ "${3:-}" =~ ^[0-9]+$ ]] && [ $# -eq 3 ] || usage
    since="$3"
fi

# Every AIXCL service across all profiles
all_services=""
for p in "${VALID_PROFILES[@]}"; do
    all_services+=" $(get_profile_services_for_profile "$p")"
done
# Retired containers (removed from compose, possibly left over from an older
# version) belong to no profile, so they count as extra wherever they exist
all_services+=" ${RETIRED_CONTAINERS[*]}"
all_services=$(tr ' ' '\n' <<< "$all_services" | sed '/^$/d' | LC_ALL=C sort -u)
profile_services=$(get_profile_services_for_profile "$profile" | tr ' ' '\n' | sed '/^$/d' | LC_ALL=C sort -u)
outside_profile=$(LC_ALL=C comm -23 <(printf '%s\n' "$all_services") <(printf '%s\n' "$profile_services"))

existing=$("${DOCKER_BIN:-docker}" ps -a --format '{{.Names}}' | LC_ALL=C sort -u)
extra=$(LC_ALL=C comm -12 <(printf '%s\n' "$outside_profile") <(printf '%s\n' "$existing"))

# Keep only containers created or started at or after --since (created
# covers one that was made but never ran). Timestamps are RFC 3339 under
# Docker and "YYYY-MM-DD HH:MM:SS.N +0000 UTC" under Podman; date -d reads
# both once the trailing zone name is dropped.
to_epoch() {
    date -d "$(sed 's/ [A-Z]*$//' <<< "$1")" +%s 2>/dev/null || echo 0
}
if [ -n "$since" ] && [ -n "$extra" ]; then
    recent=""
    while read -r name; do
        stamps=$("${DOCKER_BIN:-docker}" inspect --format '{{.Created}}|{{.State.StartedAt}}' "$name" 2>/dev/null || echo "|")
        if [ "$(to_epoch "${stamps%%|*}")" -ge "$since" ] || [ "$(to_epoch "${stamps#*|}")" -ge "$since" ]; then
            recent+="${name}"$'\n'
        fi
    done <<< "$extra"
    extra=$(sed '/^$/d' <<< "$recent")
fi

if [ -n "$extra" ]; then
    echo "Containers outside the ${profile} profile exist:"
    sed 's/^/  /' <<< "$extra"
    exit 1
fi

echo "Only ${profile} profile containers exist ($(grep -c . <<< "$outside_profile") other AIXCL services absent)"
