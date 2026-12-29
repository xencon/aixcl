#!/usr/bin/env bash
# Test 08: CLI core and stack lifecycle regressions (issue #2126)
# No running stack required -- container runtime calls are stubbed.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
_REPO_DIR="$SCRIPT_DIR"
# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/core/color.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/core/common.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/core/docker_utils.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/cli/profile.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/aixcl/commands/stack.sh"
# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"
SCRIPT_DIR="$_REPO_DIR"

log_test_start "test-08-cli-review-regressions"

_tmp_dir="$(mktemp -d)"
trap 'rm -rf "$_tmp_dir"' EXIT

check() {
    # check <description> <command...>: pass if the command succeeds
    local desc="$1"
    shift
    if "$@"; then
        log_success "$desc"
    else
        log_error "$desc"
        false
    fi
}

# ---------------------------------------------------------------------------
# Finding 3: unknown top-level command exits non-zero; help exits 0
# ---------------------------------------------------------------------------
set +e
"${_REPO_DIR}/aixcl" no-such-command >/dev/null 2>&1
unknown_exit=$?
"${_REPO_DIR}/aixcl" help >/dev/null 2>&1
help_exit=$?
set -e
check "unknown command exits non-zero (got $unknown_exit)" [ "$unknown_exit" -ne 0 ]
check "help exits 0 (got $help_exit)" [ "$help_exit" -eq 0 ]

# ---------------------------------------------------------------------------
# Finding 15: container matching is anchored -- unrelated containers whose
# names merely contain a service name are never treated as AIXCL
# ---------------------------------------------------------------------------
fake_ps_names="postgres
my-postgres
postgres-dev
search-engine
vault-dev
a9f302029b81_ollama
grafana"

# Stub the runtime: "ps --format" prints the fake container list
_fake_runtime() {
    if [ "$1" = "ps" ]; then
        printf '%s\n' "$fake_ps_names"
    fi
}
# Read by the sourced lib functions as "${DOCKER_BIN:-docker}"
# shellcheck disable=SC2034
DOCKER_BIN=_fake_runtime

running="$(aixcl_running_containers | sort | tr '\n' ' ')"
check "only AIXCL containers detected (got: $running)" \
    [ "$running" = "a9f302029b81_ollama grafana postgres " ]

fake_ps_names="my-postgres
vault-dev"
check "stack with only look-alike containers reads as stopped" \
    [ -z "$(aixcl_running_containers)" ]
unset DOCKER_BIN

# ---------------------------------------------------------------------------
# Finding 18: stack restart <svc> restarts each valid service once and
# never acts on invalid names
# ---------------------------------------------------------------------------
restart_log="${_tmp_dir}/restarts"
: > "$restart_log"
service() { echo "$2" >> "$restart_log"; }
acquire_stack_lock() { return 0; }

restart_out="$(restart ollama engine not-a-service grafana 2>&1)"
restarted="$(tr '\n' ' ' < "$restart_log")"
check "each valid service restarted exactly once (got: $restarted)" \
    [ "$restarted" = "ollama grafana " ]
check "invalid name reported as ignored" \
    grep -q "'not-a-service' is not a valid service name" <<< "$restart_out"

: > "$restart_log"
set +e
restart not-a-service >/dev/null 2>&1
only_invalid_exit=$?
set -e
check "restart with only invalid names fails (got $only_invalid_exit)" [ "$only_invalid_exit" -ne 0 ]
check "restart with only invalid names restarts nothing" [ ! -s "$restart_log" ]
unset -f service acquire_stack_lock

# ---------------------------------------------------------------------------
# Finding 27: PROFILE read from .env with surrounding quotes stripped
# ---------------------------------------------------------------------------
SCRIPT_DIR="$_tmp_dir"
printf 'FOO=1\nPROFILE="sys"\n' > "${_tmp_dir}/.env"
check "double-quoted PROFILE parsed" [ "$(_read_env_profile)" = "sys" ]
printf "PROFILE = 'bld' \n" > "${_tmp_dir}/.env"
check "single-quoted, spaced PROFILE parsed" [ "$(_read_env_profile)" = "bld" ]
rm -f "${_tmp_dir}/.env"
check "missing .env yields empty profile" [ -z "$(_read_env_profile)" ]
printf 'FOO=1\n' > "${_tmp_dir}/.env"
_write_env_profile bld
check "_write_env_profile appends when absent" [ "$(_read_env_profile)" = "bld" ]
_write_env_profile sys
check "_write_env_profile replaces when present" \
    [ "$(grep -c '^PROFILE=' "${_tmp_dir}/.env")-$(_read_env_profile)" = "1-sys" ]
SCRIPT_DIR="$_REPO_DIR"

# ---------------------------------------------------------------------------
# Finding 7: .bashrc completion cleanup never truncates when the block's
# closing "fi" is missing
# ---------------------------------------------------------------------------
fake_home="${_tmp_dir}/home"
mkdir -p "$fake_home"
printf 'export A=1\n# Added by aixcl installer\nif [ -f x ]; then\n    . x\nfi\nexport B=2\n' \
    > "${fake_home}/.bashrc"
printf 'export C=3\n# Added by aixcl installer\nexport D=4\nexport E=5\n' \
    > "${fake_home}/.bashrc.unterminated"
# shellcheck source=/dev/null
source "${_REPO_DIR}/lib/aixcl/cli.sh"
mkdir -p "${fake_home}/.local/share/bash-completion/completions"
HOME="$fake_home" install_completion >/dev/null 2>&1
check "terminated aixcl block removed, surrounding lines kept" \
    [ "$(cat "${fake_home}/.bashrc")" = "$(printf 'export A=1\nexport B=2')" ]
cp "${fake_home}/.bashrc.unterminated" "${fake_home}/.bashrc"
HOME="$fake_home" install_completion >/dev/null 2>&1
check "unterminated block leaves the rest of .bashrc intact" \
    grep -q '^export E=5$' "${fake_home}/.bashrc"

# ---------------------------------------------------------------------------
# Finding 17: a profile starts only its own services. Every compose
# depends_on target of a profile service must itself be in the profile
# (bld lacked vault-agent-grafana-bootstrap, which compose then started
# behind the profile's back)
# ---------------------------------------------------------------------------
for _p in bld sys; do
    _missing="$(get_profile_services_for_profile "$_p" | python3 -c '
import sys, yaml
profile = set(sys.stdin.read().split())
with open(sys.argv[1]) as f:
    services = yaml.safe_load(f)["services"]
missing = set()
for name in profile & set(services):
    deps = services[name].get("depends_on") or []
    missing |= set(deps) - profile
print(" ".join(sorted(missing)))
' "${_REPO_DIR}/services/docker-compose.yml")"
    check "${_p}: every compose dependency is in the profile (missing: ${_missing:-none})" \
        [ -z "$_missing" ]
done
# Every service a profile names must exist in compose: a stale name makes
# `compose pull` and `up` fail with "no such service" (#2252, found by CI)
for _p in bld sys; do
    _unknown="$(get_profile_services_for_profile "$_p" | python3 -c '
import sys, yaml
profile = set(sys.stdin.read().split())
with open(sys.argv[1]) as f:
    services = set(yaml.safe_load(f)["services"])
print(" ".join(sorted(profile - services)))
' "${_REPO_DIR}/services/docker-compose.yml")"
    check "${_p}: every profile service exists in compose (unknown: ${_unknown:-none})" \
        [ -z "$_unknown" ]
done

# The long-running credential sidecars were removed (#2252): consumers read
# the one-shot bootstrap agents' files, so compose must not define them again
check "no long-running vault-agent-postgres sidecar in compose" \
    bash -c '! grep -qE "^  vault-agent-(postgres|openwebui):" "$1"' _ "${_REPO_DIR}/services/docker-compose.yml"

log_test_pass "CLI review regressions covered"
