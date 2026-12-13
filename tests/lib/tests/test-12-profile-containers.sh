#!/usr/bin/env bash
# Test 12: tests/lib/check-profile-containers.sh flags AIXCL containers outside
# a profile (#2139). No running stack required: DOCKER_BIN points at a stub
# that reports a fixed container list and fixed timestamps.

set -e

_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
_tmp_dir="$(mktemp -d)"
trap 'rm -rf "$_tmp_dir"' EXIT

# shellcheck source=/dev/null
source "${_REPO_DIR}/tests/lib/test-framework.sh"

log_test_start "test-12-profile-containers"

CHECK="${_REPO_DIR}/tests/lib/check-profile-containers.sh"

# Stub engine. ps -a lists $STUB_NAMES; inspect prints "<created>|<started>"
# in Podman's format: OLD for names in $STUB_OLD, NEW otherwise.
cat > "${_tmp_dir}/engine" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    ps) tr ' ' '\n' <<< "$STUB_NAMES" ;;
    inspect)
        name="${!#}"
        if [[ " $STUB_OLD " == *" $name "* ]]; then
            echo "2026-01-01 00:00:00.0 +0000 UTC|2026-01-01 00:00:01.0 +0000 UTC"
        else
            echo "2026-12-08 12:00:00.0 +0000 UTC|2026-12-08 12:00:01.0 +0000 UTC"
        fi
        ;;
esac
EOF
chmod +x "${_tmp_dir}/engine"
export DOCKER_BIN="${_tmp_dir}/engine"
SINCE=$(date -d "2026-06-01" +%s)

check() {
    # check <description> <expected exit> <args...>
    local desc="$1" expected="$2"
    shift 2
    local rc=0
    "$CHECK" "$@" > "${_tmp_dir}/out" 2>&1 || rc=$?
    if [ "$rc" -eq "$expected" ]; then
        log_success "$desc"
    else
        log_error "$desc (exit $rc, expected $expected)"
        sed 's/^/    /' "${_tmp_dir}/out"
        exit 1
    fi
}

export STUB_OLD=""
export STUB_NAMES="ollama vault postgres grafana vault-agent-postgres-bootstrap my-postgres unrelated"
check "Only bld containers plus unrelated ones: passes" 0 bld

export STUB_NAMES="ollama vault postgres vault-agent-postgres-bootstrap vault-agent-openwebui-bootstrap vault-agent-grafana-bootstrap"
check "Open WebUI agent under bld (#2126 leak): fails" 1 bld
grep -q "vault-agent-openwebui-bootstrap" "${_tmp_dir}/out" || { log_error "Leaked container not named in output"; exit 1; }
log_success "Leaked container is named in the output"

export STUB_NAMES="ollama vault open-webui pgadmin vault-agent-openwebui-bootstrap"
check "Same containers under sys: passes" 0 sys

export STUB_NAMES="ollama vault open-webui pgadmin"
export STUB_OLD="open-webui pgadmin"
check "Leftover sys containers older than --since: passes" 0 bld --since "$SINCE"
export STUB_OLD="pgadmin"
check "A sys container started after --since: fails" 1 bld --since "$SINCE"

check "Unknown profile: usage error" 2 nope
check "Bad --since value: usage error" 2 bld --since soon

log_test_pass "check-profile-containers.sh judges profile membership correctly"
