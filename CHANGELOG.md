# Changelog

All notable changes to the AIXCL project will be documented in this file.

## [Unreleased]

## [v1.1.81] - 2026-12-29

### Summary

Release candidates and a pre-tag verify gate: `release tag --rc` publishes a signed `vX-rc.N` prerelease, `release promote` tags the final on the tested commit, `release verify` stops a release before tagging, and `release.yml` refuses an unsigned or unverified tag. Test skips are now reported as skips, the unused Vault sidecars are gone, the `main` and `dev` rulesets require signed commits and passing checks, and a ruleset protects `v*` tags.

### Upgrade Notes

- [x] **Removed Vault sidecar containers**: `vault-agent-postgres` and `vault-agent-openwebui` no longer exist. Services read their credentials from the one-shot bootstrap agents' files, as before. After an upgrade, `./aixcl stack stop` and `./aixcl stack start` clean up any old copies still running.
- [x] **New release flow**: tag a candidate with `./aixcl release tag --rc`, test it, then run `./aixcl release promote`. A plain `release tag` is refused without a candidate on the same commit (`--no-rc` skips that with a warning). `./aixcl release verify` runs before every tag; `--skip-verify <check>` bypasses one check and records it on the release issue. See `docs/developer/enforcement-model.md`.
- [x] **Open WebUI v0.14.3 includes security fixes**: the image moves from v0.14.0 to v0.14.3.

### Security

- [x] **Release tags must be signed and verified (closes #2244)**: `release.yml` queries the tag through the GitHub API and fails unless GitHub reports it verified. Tags before v1.1.80 are exempt. Candidate tags publish as prereleases and never become the latest release.
- [x] **Repository rulesets (closes #2246)**: the `main` and `dev` rulesets require signed commits and 23 named status checks that run on every pull request; a new `release-tags` ruleset (closes #2245) blocks deletion and update of `v*` tags. Admin bypass is unchanged.

### Added

- [x] **Release candidates (closes #2242)**: `release tag --rc` creates a signed `vX-rc.N` and publishes a prerelease; `release promote` creates the final signed tag on the newest candidate's exact commit and refuses if `main` moved past it; `release status` lists candidates. Covered by the library test `test-20-release-candidates`.
- [x] **Pre-tag verify gate (closes #2243)**: `release verify` checks the signing key, a clean tree, changelog coverage of every commit since the last tag, CI on `main`, the release merge and fork tags. `prep`, `tag` and `promote` run it and stop on failure.
- [x] **Enforcement model document (closes #2241)**: `docs/developer/enforcement-model.md` records each practice, its enforcement point, what is on now, and what waits for more contributors, plus the ruleset commands and the tag immutability policy.
- [x] **Test skip contract (closes #2247)**: a skipped test exits 77 and is recorded as SKIP with its reason; `log_check_skip` skips one check inside a running test. `./aixcl checks test-skips` and a CI job fail any skip that bypasses the helpers.

### Changed

- [x] **Full test run keeps the stack up for the apps suite (closes #2248)**: the stack-stop test now runs right after the apps suite, so `test-inference-api` executes its assertions in `./aixcl test all`.
- [x] **Image and action bumps (closes #2286)**: the dependency updates below, with both CodeQL action pins moved together because the two steps must run the same version.
  - Bump hashicorp/vault from 2.2.2 to 2.2.3 in /services
  - Bump grafana/grafana from 13.4.0 to 13.4.1 in /services
  - Bump ollama/ollama from 0.40.22 to 0.40.26 in /services
  - Bump google/cadvisor from v0.61.1 to v0.62.0 in /services
  - Bump open-webui/open-webui from v0.14.0 to v0.14.3 in /services
  - Bump softprops/action-gh-release from 3.0.5 to 3.1.1

### Fixed

- [x] **Unused Vault sidecars removed (closes #2252)**: the two long-running agents fetched credentials once, never retried, and wrote them where nothing read them. They are removed with their orphaned consumer scripts; old container names stay recognised so an upgrade cleans them up.
- [x] **Node exporter duplicate filesystem metrics (closes #2253)**: `/run/user` is excluded, which stops the duplicate-mount error logged on every scrape under WSL2.
- [x] **JSON exporter exit code (closes #2254)**: exit 2 on SIGTERM was reproduced with the image alone and documented as upstream behaviour in `services/CONTEXT.md`.
- [x] **Unused pgAdmin config volume removed (closes #2268)**: `aixcl-pgadmin-config` is no longer declared or created.
- [x] **Release verify matches Dependabot commits (closes #2289)**: the changelog check matches a commit subject with or without its conventional prefix.
- [x] **Release prep hint names the candidate flow (closes #2292)**: the closing hint of `release prep` sent the maintainer to a bare `release tag`, which is refused without a candidate. It now names `tag --rc` and `promote`; a library test fails if it regresses.



## [v1.1.80] - 2026-12-13

### Summary

Release hygiene release: release tags are GPG-signed and verified, `release finish` keeps the fork's tags in step with upstream, the changelog draft includes `[OVERRIDE]` commits, release notes carry every changelog section, docs and hooks match the code, the standard contributor-fork setup is documented, every release page is generated from this changelog, and no model is installed by default. Every release tag from v1.1.80 on is signed.

### Upgrade Notes

- [x] **Signing key required for release tag**: `./aixcl release tag` needs `user.signingkey` configured. Without a terminal (an agent session), the key must already be cached in gpg-agent; otherwise the command stops before any side effect and should be run from a terminal. Verify a release with `git tag -v v1.1.80`.
- [x] **Forks**: configure a fork as described in `DEVELOPMENT.md` under "Fork Workflow": Issues, Wiki and Actions off; branches and tags mirror upstream; no GitHub Releases on the fork. Sync `dev` with `git fetch upstream` and `git merge --ff-only upstream/dev`, not `git pull origin dev`.
- [x] **Git hooks**: run `./scripts/utils/setup-hooks.sh` once. It installs the commit-time hooks and the push-time hooks (link check, security tests, library tests).
- [x] **No model installed by default**: `./aixcl stack start --profile sys` no longer downloads a model. Install one yourself with `./aixcl models add <model>`; the README recommends `qwen3.5:4b`, the model the maintainer tested.

### Security

- [x] **GPG-signed release tags (PR #2228)**: `release tag` creates the tag with `git tag -s` and verifies it with `git tag -v` before pushing. If signing or verification fails, the tag is removed, so an unsigned tag is never pushed. A readiness check runs before any checkout or pull: a signing key must be configured and, without a terminal, cached in gpg-agent (the same check used for agent commits). Covered by the library test `test-16-release-signed-tag`. Documented in `docs/developer/gpg-signed-commits.md` and the release skill.

### Added

- [x] **Fork tag push in release finish (closes #2218)**: after syncing the fork's `dev` and `main`, `./aixcl release finish` pushes every upstream tag the fork lacks: the new release tag and any older gaps. It never pushes local-only tags. A failed push prints the manual command and does not fail finish. Covered by the library test `test-15-release-fork-tags`.

### Fixed

- [x] **Changelog draft includes OVERRIDE commits (closes #2235)**: `release prep` drafts the changelog with git-cliff, which skipped commits titled `[OVERRIDE] type: ...` as unparseable, so the draft for an override-only release came out empty. A preprocessor in `cliff.toml` now strips the prefix, and the commit lands in its conventional group. Covered by the library test `test-17-changelog-draft-override`.
- [x] **Release notes carry every changelog section (closes #2255)**: the release workflow copied only Summary, Added, Changed, Fixed and Removed into GitHub release notes, silently dropping Upgrade Notes, Security and Documentation. The transform now lives in `scripts/utils/release-notes.sh` with the library test `test-18-release-notes`, and the release template moves to v3.1.
- [x] **Failed tag push no longer ignored (PR #2228)**: `release tag` used to ignore a failed `git push` of the tag and wait 300 seconds for a release that could not appear. It now stops with the retry command.

### Removed

- [x] **Automatic default model download (PR #2266)**: no profile sets `DEFAULT_MODEL` and `stack start` never pulls a model; a model arrives only through `./aixcl models add`. The library test `test-14-no-model-download` fails if a profile names a model or start pulls one.

### Documentation

- [x] **Docs, skills and hooks aligned with the code (closes #2255)**: the signing docs and release skill state that published release tags are never moved, and the current commit and merge policy; the retrospective template is single-agent; `DEVELOPMENT.md` describes the branch protection actually enforced; the pre-commit setup documents one hook system; `tests/README.md` lists every suite and the shared-stack order; `docs/README.md` lists the service contracts.
- [x] **Standard fork setup (closes #2220)**: the `DEVELOPMENT.md` Fork Workflow section covers remote setup, the fork repository settings with the reason for each, the tags-and-releases rule, and why this repository routes work through a fork. `dev` sync commands in `DEVELOPMENT.md` and `docs/developer/development-workflow.md` use `upstream` with a fast-forward-only merge. Their release steps point to `./aixcl release` in place of the old hand-made `dev` to `main` PR.
- [x] **Changelog is the complete source for every release page (closes #2264)**: one entry per tag, and every GitHub release page is generated from its entry by `scripts/utils/release-notes.sh` (release template v3.2). Covered by the library test `test-18-release-notes`.

## [v1.1.79] - 2026-12-12

### Summary

Ready-to-code release: a fresh sys install now pulls a verified coding model, qwen3.5:4b, on its first start, and Loki is documented as a store for app-pushed logs, so Grafana no longer carries log alerts that could never fire.

### Upgrade Notes

- [x] **First sys start downloads the default model**: if `qwen3.5:4b` is not installed, `./aixcl stack start --profile sys` pulls it once (about 3.4 GB) after services are healthy. A failed pull only warns. Set `AIXCL_SKIP_DEFAULT_MODEL=1` to skip it, or change `DEFAULT_MODEL` in `config/profiles/sys.env`. The bld profile does not pull a model.
- [x] **Grafana holds no alert rules**: all alerting is in `prometheus/alerts.yml`. Grafana removes its two old Loki log rules through `deleteRules` when it restarts.

### Added

- [x] **Profile default model (closes #2210)**: `DEFAULT_MODEL` in a profile env file now takes effect. `stack start` pulls the model through the same path as `./aixcl models add`, only when it is missing. The sys default is `qwen3.5:4b`, an official Ollama library model (Apache 2.0, layer hashes checked against the library page). It stays fully on an 8 GB GPU at the platform's 32K context and returns structured tool calls. `qwen2.5-coder:7b` was evaluated and rejected: it returned tool calls as plain text. Covered by the new library test `test-14-default-model`.

### Changed

- [x] **Loki is store-only (closes #2194)**: the platform does not ship container logs (Alloy is deprecated), so Grafana's two Loki rules, which could never fire, are removed. Loki and its Grafana datasource stay for logs that apps push to it. The README, service contract and security runbook point to `./aixcl stack logs` for container logs.
- [x] **Docs use qwen3.5:4b**: README quick start, `models` help and developer guides replace the `qwen2.5-coder:0.5b` examples.

### Removed

- [x] **Unused Grafana dashboard backups (closes #2208)**: `grafana/provisioning/dashboards-backup/` is removed; no dashboard provider loaded it.

## [v1.1.78] - 2026-12-12

### Summary

Alerting cleanup release: Prometheus becomes the single source of metric alert rules with promtool unit tests in CI, the GPU memory alert no longer fires just because a model is loaded, and Loki reports ready in about 1.5 seconds instead of 16, so stack start no longer ends with Loki still starting.

### Upgrade Notes

- [x] **Restart the stack after pulling**: `prometheus/alerts.yml` and `loki/loki-config.yml` are single-file bind mounts. A `git pull` replaces the file and the running container keeps reading the old one until restarted; a Prometheus `/-/reload` is not enough. Run `./aixcl stack restart --profile <profile>`.
- [x] **One alert rule file (supersedes the v1.1.77 note)**: metric alert rules live only in `prometheus/alerts.yml`. Grafana keeps just the two Loki log rules, and removes its 18 duplicate rules through `deleteRules` when it restarts. The System Overview "Firing Alerts" panel now shows Prometheus alerts.

### Changed

- [x] **Prometheus is the single source of alert rules (closes #2191)**: 17 Grafana rules duplicated Prometheus rules and one more duplicated `PrometheusTargetDown`; all 18 are removed, along with five comment-only Grafana alerting files. The "Firing Alerts" panel is now a table over Prometheus `ALERTS`, because Grafana's alert list panel shows only Grafana-managed alerts.
- [x] **promtool unit tests for alert rules (closes #2192)**: `prometheus/alerts.test.yml` covers each false positive fixed in #2176 and #2190 and proves the rules still fire on a real problem. CI runs it with the pinned Prometheus image.

### Fixed

- [x] **Loki reported starting after the rest of the stack (closes #2198)**: Loki starts in about 0.3s, but `/ready` waited about 16s for two multi-node settings: a 15s ingester readiness delay and a 10s query-scheduler lookup interval. With `min_ready_duration: 0s` and `scheduler_dns_lookup_period: 1s`, Loki is ready about 1.5s after start, measured live on every run.
- [x] **GPU memory alert fired while a model was loaded (closes #2190)**: Ollama fills VRAM on purpose, so `GPUHighMemoryUsage` now stays quiet while a model is resident. It still fires when VRAM stays above 90% with no model loaded, and when the Ollama model metrics are missing. The annotations now name the GPU by uuid.
- [x] **Vault messages suggested loopback pinentry (closes #2193)**: CLI hints and the escape-hatch ADR no longer suggest `--pinentry-mode loopback`; vault help explains how the gpg-agent cache works instead.

## [v1.1.77] - 2026-12-12

### Summary

Observability repair release: Loki queries work again after hanging since v1.1.75, false-positive alerts on a healthy stack are gone from both Prometheus and Grafana, new checks catch both classes of bug, and seven stack images are bumped.

### Upgrade Notes

- [x] **WSL GPU XID counters**: nvidia_gpu_exporter 2.x reports XID events as not supported on WSL, so the new XID counters stay empty there. Harmless; GPU memory and utilization metrics are unaffected.
- [x] **Grafana and Prometheus alert rules are separate**: Grafana evaluates its own rules from `grafana/provisioning/alerting/alert-rules.yml`, and the System Overview "Firing Alerts" panel shows those. Local rule changes must be made in both files.

### Added

- [x] **Loki query regression check (closes #2182)**: command test test-03 and the Core Containers CI job now run a real Loki label query, which must answer within 5 and 10 seconds respectively. `/ready` stayed green throughout #2178. Verified live: the check fails on the pre-fix config and passes on the fix.
- [x] **Alert rule validation in CI (closes #2182)**: a new Documentation Checks job runs `promtool check rules` on `prometheus/alerts.yml` with the Prometheus image pinned in compose.

### Changed

- [x] **Stack image bumps (closes #2180)**: ollama 0.40.22, prometheus v3.17.0, grafana 13.4.0, nvidia_gpu_exporter 2.2.0 and pgadmin4 9.20.0. Earlier in the cycle Dependabot bumped blackbox-exporter to v0.30.0 (#2170), ollama to 0.40.21 (#2171), open-webui to v0.14.0 (#2172) and nvidia_gpu_exporter to 2.1.0 (#2173). Verified on a live sys stack: all services healthy, command suite 12/12, inference on two models.
- [x] **Cache-checked agent commits (closes #2174)**: in a supervised interactive session an agent may run a signed `git commit` itself, but only after confirming the signing key is cached in gpg-agent, and under `timeout 30`; otherwise it hands the command to the operator. Unattended automation still never signs with a human key. See `docs/developer/gpg-signed-commits.md`.

### Fixed

- [x] **Loki queries hung since v1.1.75 (closes #2178)**: after Loki's gRPC was bound to localhost, the query frontend still advertised an auto-detected interface address that the querier could not reach, so every query timed out and Grafana's log alert rules fired on evaluation errors. `frontend.address` is now pinned to `127.0.0.1`.
- [x] **False-positive alerts on a healthy stack (closes #2176)**: `PrometheusStorageHigh` divided by a zero size-retention limit and fired permanently after about two hours; it now evaluates only when a size limit is set. The rollback-rate rule excludes the `webui` database, whose connection pool rolls back on every return. The cache-hit rule needs more than 10 block accesses per second, so single reads at idle no longer trip it. Fixed in both Prometheus and Grafana rule sets.
- [x] **Leftover containers after a WSL shutdown (closes #2161)**: stop and start now remove exited AIXCL containers and Podman storage orphans, in passes that respect compose dependencies.
- [x] **Close Linked Issues startup failure (closes #2160)**: GitHub now blocks `pull_request_target` on public repositories by default; the workflow runs on push to dev and looks up the merged pull request instead.

## [v1.1.76] - 2026-12-08

### Summary

Test and CI hardening release: CI now starts the real containers and checks profile membership, the command suite fails on any all-interface listener, ShellCheck is pinned so a new release cannot turn CI red, and forks can no longer publish releases.

### Upgrade Notes

- [x] **ShellCheck 0.12.0 required locally**: CI pins ShellCheck v0.12.0, `scripts/checks/check-environment.sh` warns below 0.12.0, and the pre-commit hook now runs the system `shellcheck` instead of a bundled copy. Install 0.12.0 from the GitHub release (see README).
- [x] **Network binding test moved**: `tests/security/test_network_bindings.sh` is removed. Its replacement is command test test-09, which runs inside `./aixcl test command` and starts and stops the stack itself.

### Added

- [x] **Core containers in CI (closes #2138)**: a new Core Containers workflow starts the bld profile through the real CLI on pull requests touching services, runtime scripts or config, and checks every service healthy, Vault unsealed, a PostgreSQL login and the Ollama API, without loading a model. A deliberate postgres 18.7 file-logging break made it fail as intended.
- [x] **Network binding command test (closes #2137)**: test-09 records the host's all-interface listeners with the stack stopped, starts sys and fails on any new one, so a service falling back to a `0.0.0.0` default is caught. Verified live: passes on the current stack and fails with `OLLAMA_HOST=0.0.0.0`.
- [x] **bld profile command test (closes #2139)**: test-10 starts bld and fails if the start creates any container outside the profile, such as the Open WebUI sidecar leak fixed in v1.1.74. The Core Containers job runs the same check.

### Changed

- [x] **Quick and library tests on pull requests (closes #2140)**: Quick Tests now run on pull requests to dev and main, not only after a push to dev.
- [x] **Releases publish only from the canonical repository (#2156)**: the release workflow is skipped on forks, where a pushed tag used to publish a stray release.
- [x] **softprops/action-gh-release 3.0.5**: patch bump of the action that publishes releases (pinned by SHA).

### Fixed

- [x] **Shell Script Linting red on every pull request (closes #2152)**: the ShellCheck action pulled the latest release at run time, and v0.12.0 added SC2337 and SC2336 findings in 15 scripts. CI now pins v0.12.0 and all 38 findings are fixed (pipes into `grep -q` rewritten as here-strings or process substitution).

## [v1.1.75] - 2026-12-02

### Summary

Hardening release: every stack service now listens on localhost only, test state backups live outside the repository and clean up after themselves, and a new check keeps the repository client-agnostic.

### Upgrade Notes

- [x] **Stack services are reachable from this machine only**: every service binds to `127.0.0.1` instead of all interfaces, and the Alertmanager cluster port is disabled. Anything reaching the stack from another host (including a browser on a WSL2 host using a non-localhost address) now needs an SSH tunnel or a reverse proxy. Clients on the same machine are unaffected.
- [x] **Ollama listens on `127.0.0.1:11434`**: the address is set in the compose file, so an `OLLAMA_HOST` value in `.env` does not change it. Clients on the same machine keep using `http://localhost:11434`.
- [x] **Test backups moved**: test runs keep their state backups in `~/.local/state/aixcl/test-backups` (override with `AIXCL_TEST_BACKUP_DIR`) instead of `tests/.backup/`, and delete each one after a successful restore. Old `tests/.backup/` contents can be removed.

### Changed

- [x] **Client-agnostic repository text (closes #2143)**: docs, governance, skills, rules and tools describe interfaces (MCP-compatible, OpenAI-API-compatible) instead of naming AI coding client products. The new `./aixcl checks client-names` enforces it in `checks all`, the pre-commit hook and CI.

### Fixed

- [x] **Bind every stack service to localhost (closes #2135)**: Ollama, Prometheus, Grafana, Loki, cAdvisor, node exporter, GPU exporter and PostgreSQL exporter listened on all interfaces under host networking. Verified live: 0 all-interface listeners with 21/21 services healthy and Prometheus targets up.
- [x] **Keep test state backups out of the repository (closes #2136)**: a commit made while tests were running failed the pre-commit generated-files check because backups sat in `tests/.backup/`. A failed restore now keeps its backup and reports it. Verified live: `./aixcl test command` 10/10 leaving 0 backups, and the pre-commit check passed mid-run.

## [v1.1.74] - 2026-12-02

### Summary

Hardening release: 27 CLI core and stack lifecycle review findings fixed and verified on a live stack, and PostgreSQL 18.7 with logging moved to stderr so the new image starts.

### Upgrade Notes

- [x] **PostgreSQL logs moved to the container log**: PostgreSQL no longer writes files under `/var/log/postgresql` inside the container (they were never persisted). Read them with `podman logs postgres` (or `docker logs postgres`).
- [x] **`stack stop` only stops AIXCL containers**: the forced-shutdown fallback used to stop every running container on the host; it now stops only containers whose names exactly match an AIXCL service.
- [x] **Exit codes**: an unknown `./aixcl` command now exits non-zero, and `./aixcl stack status` exits 0 and prints the full report whether the stack is running or stopped.
- [x] **bld profile includes the Grafana bootstrap agent**: Grafana needs the password it writes on first start; `stack status` on bld now counts 16 services.

### Changed

- [x] **PostgreSQL 18.6 to 18.7 (closes #2122)**: Dependabot bump, made startable by the logging change below.

### Fixed

- [x] **PostgreSQL logs to stderr only (closes #2101)**: 18.7 ships `/var/log/postgresql` as `root:root 755`, so the server could not open its log file and exited, taking Open WebUI and the postgres exporter down. Log-file settings removed from both compose files; `rotate-credentials.sh` reads the container log instead. A stray comment inside the SSL compose `command:` block, which reached postgres as literal arguments, is removed. Verified live on 18.7: 21/21 healthy.
- [x] **CLI core and stack lifecycle review findings (closes #2126)**: 27 findings. Security: manifest values quoted as inert data, Vault tokens kept out of argv, `.env` and the init marker owner-only, pgAdmin server list built with a JSON serializer. Correctness: anchored container matching (unrelated containers such as `my-postgres` are never treated as AIXCL), `stack status` no longer aborts under errexit, `stack restart` validates names and takes the stack lock, a failed image pull no longer aborts a start with cached images, profile-filtered start of Vault-dependent services and sidecars, no stale Vault image fallback. Every runtime finding verified on a live stack.

## [v1.1.73] - 2026-12-01

### Summary

Component update release: Vault 2.2.2, Ollama 0.40.19 and NVIDIA GPU exporter 2.0.0, verified together on a live stack (Vault upgraded in place on 2.0.4 storage), plus a Dependabot rule that keeps PostgreSQL major versions out of routine image bumps.

### Upgrade Notes

- [x] **Ollama converts existing models on first run**: from 0.40.2, models pulled by older versions are upgraded in the background the first time they run, and the original copy is kept as a backup, so the model volume temporarily holds both. Going back below 0.40 after deleting the backups means re-pulling models.
- [x] **Ollama sampler defaults on `/v1` endpoints**: OpenAI-compatible endpoints no longer force `temperature`/`top_p` to 1.0 when the client sends none; each model's own defaults apply.
- [x] **Ollama inference not yet verified on 0.40.19**: the server was verified healthy, but a `/v1/chat/completions` test was deferred to after the release. Run `tests/apps/test-inference-api.sh` with a model pulled after upgrading.

### Changed

- [x] **Vault 2.0.4 to 2.2.2 (closes #2092)**: all seven Vault services bumped; the `IPC_LOCK` capability is removed because Vault 2.2 images no longer call `mlock()` and `vault/vault.hcl` already sets `disable_mlock = true`. Verified live: 2.2.2 unsealed storage and keys created by 2.0.4, 21/21 services healthy. The 2.1/2.2 important changes (lowercase policy paths, duplicate HCL attributes, auth tune `sudo`, rekey token) were checked and none apply.
- [x] **Ollama 0.34.1 to 0.40.19 (closes #2090)**: runtime core update; starts healthy and the entrypoint still drops to UID 1000. See Upgrade Notes.
- [x] **NVIDIA GPU exporter 1.15.1 to 2.0.0 (closes #2089)**: the exporter now reads NVML directly instead of running `nvidia-smi`, and exits at startup if NVML is missing (the profile already skips it without the NVIDIA Container Toolkit). Verified live: all five metrics used by the dashboards and alerts are present.
- [x] **Dependabot ignores PostgreSQL major versions (closes #2116)**: a major PostgreSQL version needs a data migration, never a routine image bump; minor and patch bumps still come through.

### Deferred

- **Durable PostgreSQL logging (#2101)**: PostgreSQL stays on 18.6 until it lands.

## [v1.1.72] - 2026-11-30

### Summary

Maintenance and hardening release: stack images refreshed (Open WebUI 0.13 with database migrations, Prometheus 3.16, Grafana 13.3, Alertmanager 0.35 and more), GitHub Actions pinned to commit SHAs, the peer-agent integration removed, and Dependabot now tracks compose images; two image regressions found in live testing (Grafana bash removal, PostgreSQL 18.7 log directory) are fixed.

### Upgrade Notes

- [x] **Back up the Open WebUI database before upgrading**: Open WebUI 0.13 runs schema migrations on first start. Verified on a clean install; existing deployments should back up the `webui` PostgreSQL database first.
- [x] **PostgreSQL stays on 18.6**: 18.7 changed `/var/log/postgresql` to `root:root 755`, so the server (uid 999) cannot open its log file and refuses to start. Do not take a PostgreSQL 18.7 bump until the durable logging fix in #2101 lands.

### Changed

- [x] **Routine stack image refresh (closes #2087)**: Alertmanager v0.35.1, Prometheus v3.16.0, Grafana 13.3.2, Loki 3.7.11, cAdvisor v0.61.1, Node Exporter v1.13.1, Blackbox Exporter v0.29.1, Postgres Exporter v0.21.1, pgAdmin 9.19.0; git-cliff 2.14.2 in README.md. Release notes reviewed; the Alertmanager 0.35 and Prometheus 3.15 breaking changes do not affect this configuration.
- [x] **Open WebUI v0.11.3 to v0.13.5 (closes #2088)**: Includes database migrations and optional MFA (off unless `ENABLE_MFA` is set). Full migration chain verified on a clean install.
- [x] **Dependabot tracks compose images and targets dev (closes #2086)**: `.github/dependabot.yml` used the `docker` ecosystem, which only reads Dockerfiles, so no image PR had ever been opened; it now uses `docker-compose` and sets `target-branch: dev` for both ecosystems. Takes effect once this release puts the config on main.
- [x] **GitHub Actions pinned to commit SHAs (closes #2080)**: every `uses:` reference is pinned to a full SHA with a version comment, enforced by the new `./aixcl checks action-pins` guard.
- [x] **Peer-agent integration removed (closes #2079)**: agent configuration, skills mirror, model checks, server helper and related docs removed; skills and governance docs updated to a single-agent workflow.
- [x] **Bump github/codeql-action from 4.39.3 to 4.39.5 (closes #2083)**
- [x] **Trailing whitespace normalized (closes #2084)**: whitespace-only cleanup of 29 config, script and test files; no behavioral change.

### Fixed

- [x] **Grafana entrypoint runs under POSIX sh (closes #2099)**: Grafana 13.3 removed bash from its Alpine image, so `scripts/runtime/grafana-entrypoint.sh` exited 127. The script now uses `#!/bin/sh`. Verified: first start sets the admin password from Vault.
- [x] **PostgreSQL pinned back to 18.6 (closes #2100)**: see Upgrade Notes. Verified: clean init creates the `webui` database and Open WebUI starts.
- [x] **Stack init lists bash-completion before the shell reload (closes #2097)**: the completion installer also rewrites `~/.bashrc`, so one reload now covers both it and the Podman entries init adds.

### Deferred to v1.1.73

- **Ollama 0.40.19 (#2090)**: starts healthy and runs as UID 1000; inference test pending
- **NVIDIA GPU exporter 2.0.0 (#2089)**: major version with an NVML backend default; GPU metrics check pending
- **Vault 2.2.2 (#2092)**: needs an upgrade-path test from existing 2.0.4 storage
- **Durable PostgreSQL logging (#2101)**

## [v1.1.71] - 2026-11-13

### Summary

Maintenance release: PostgreSQL now resyncs its admin password from Vault on every start, so a Vault-only reinit no longer breaks Postgres-dependent services; the merge-readiness gate matches CI for Dependabot and override PRs; three GitHub Actions bumps.

### Changed

- [x] **Bump docker/setup-buildx-action from 4.3.0 to 4.4.1 (closes #2062)**
- [x] **Bump softprops/action-gh-release from 3.0.3 to 3.0.4 (closes #2067)**
- [x] **Bump github/codeql-action from 4.38.0 to 4.39.3 (closes #2068)**

### Fixed

- [x] **PostgreSQL admin password resyncs from Vault on every start (closes #2059)**: `postgres-secret-entrypoint.sh` previously only rotated the password when an `OLD_POSTGRES_PASSWORD` was supplied, which nothing ever set, so a Vault-only reinit against kept Postgres data left Open WebUI and other dependents failing authentication. The entrypoint now runs a temporary socket-only server (no TCP listener, trust auth confined to a private 0700 directory), sets the admin role to the current Vault secret, then starts normally. The password is passed on stdin and SQL-escaped. New `tests/workflow-tests/test-postgres-password-resync.sh` covers first init, plain restart, Vault-only reinit, and a metacharacter password in a throwaway container. Live full-stack verification deferred to post-release.
- [x] **Merge-readiness gate mirrors CI title exemptions (closes #2069)**: `./aixcl checks pr-ready` no longer blocks green Dependabot PRs on title format and accepts `[OVERRIDE]` PRs without an issue reference, matching `pr-validation.yml`.

### Documentation

- [x] **Vault key/data mismatch recovery documented (closes #2051)**: `docs/developer/vault-integration.md` covers the wipe-and-reinit path; its manual Postgres `ALTER ROLE` step is superseded by the automatic resync above.



## [v1.1.70] - 2026-09-17

### Summary

Maintenance release: skill authoring cleanup, a stale reference-doc fix, nine routine component bumps verified live, and clearer Vault unseal-failure diagnostics.

### Changed

- [x] **Housekeeping batch: skill sizes, update-reference drift, version bumps (closes #2049)**: split 4 oversized SKILL.md files (delegate, housekeeping, release, add-service) into `references/` for the 5KB progressive-disclosure limit, mirrored byte-identical into `.agent-mirror/skills/`. Fixed stale inventory in the `check-updates` skill's own reference doc (missing blackbox-exporter/json-exporter, stale docker/setup-buildx-action row). Bumped Ollama, Open WebUI, Loki, Alertmanager, Grafana, NVIDIA GPU Exporter, pgAdmin 4, git-cliff, and github/codeql-action to latest. Ollama verified live: v0.34.1 healthy, `/v1/chat/completions` responding correctly with a real inference result.
- [x] **Vault stays pinned at 2.0.4 this cycle**: a `2.1.1` bump was drafted and reverted mid-review after an unseal failure was observed against a local test volume; further investigation traced that failure to a stale local key/data pairing on the test machine, unrelated to the Vault version. No storage-format incompatibility was found.

### Fixed

- [x] **Vault reports a clear diagnosis when unseal keys do not match the current storage (closes #2051)**: `vault-init.sh` and `vault-unseal.sh` now inspect Vault's own `/v1/sys/unseal` response at the threshold-reached submission. A genuine key/data mismatch returns a distinct `cipher: message authentication failed` error, now surfaced with the wipe-and-reinit recovery command instead of a generic "still sealed" message. Live-verified against a real mismatched instance, a real successful unseal, and a malformed-share failure (correctly falls through to the generic message).




## [v1.1.69] - 2026-08-26

### Summary

Maintenance release: recurring peer-agent default-model EOL fixes and a new model-liveness check, a reverted stale-branch config regression, routine stack service image updates, and an Ollama runtime-core bump -- all verified live.

### Added

- [x] **Delegate skill shared server, default-model delegation, bounded parallelism (closes #2018)**: shared `agent server` process with `--attach`, no hardcoded model, 2-tier fallback, up to 3 concurrent delegations.
- [x] **Dynamic peer-agent model liveness check (closes #2026)**: `./aixcl checks models` derives the model list from the agent config's own provider block and probes the configured `model`/`small_model` defaults through the shared server, failing only if a default is dead.

### Changed

- [x] **Bump docker/setup-buildx-action from 4.2.0 to 4.3.0 (closes #2031)**
- [x] **Bump github/codeql-action from 4 to 4.37.4 (closes #2021)**
- [x] **Update 10 stack service images to latest patch/minor versions (closes #2036)**: Open WebUI, Grafana, Loki, Vault, PostgreSQL, Prometheus, Alertmanager, Node Exporter, JSON Exporter, NVIDIA GPU Exporter. Verified live at 21/21 services healthy.
- [x] **Update Ollama from v0.31.2 to v0.33.0 (closes #2037)**: runtime-core bump. Verified live: inference tested against an existing model, OpenAI-compatible endpoint (`/v1/chat/completions`) confirmed responding correctly, 21/21 services healthy.

### Fixed

- [x] **Test-03-stack-status no longer fails on stopped-stack exit code (closes #2020)**
- [x] **Default peer agent to NVIDIA model, local as last resort (closes #2016)**
- [x] **Dead peer-agent default model after NVIDIA deepseek-v4 EOL (closes #2024)**
- [x] **Dead safety agent model replaced with live nemotron-safety-guard (closes #2028)**: NVIDIA retired `nemotron-3-content-safety`; replaced with `nvidia/llama-3.1-nemotron-safety-guard-8b-v3`.
- [x] **Reverted PR #2030's stale agent config template regression on main (closes #2033)**: a month-stale branch had been merged directly to `main`, clobbering `dev`'s permission block, provider schema, and live model catalog; restored `dev`'s current state.
- [x] **Dead peer-agent default model nvidia/z-ai/glm-5.2 (closes #2035)**: NVIDIA retired `z-ai/glm-5.2`; replaced with live-candidate-probed `nvidia/moonshotai/kimi-k3` after confirming tool-call support.

### Documentation

- [x] **Add stale-identifier-after-rename example to delegate skill tier 1**
- [x] **Document agent config server-restart caveat in delegate skill**
- [x] **Sharpen CLAUDE.md GPG, stack-op, and release guardrails (closes #2023)**



## [v1.1.68] - 2026-07-24

### Summary

Release v1.1.68 -- Security hardening release: removes a hardcoded Vault auth token and its dead HCL configs, narrows the Vault listener to loopback, closes a plaintext-password exposure in pgAdmin's config generator and in postgres statement logging, and aligns postgres/open-webui restart policy with the rest of the stack.

### Fixed

- [x] **Remove hardcoded Vault auth token and dead agent HCL configs**: Three Vault Agent HCL configs carried a hardcoded auth token and were never actually invoked by any container's `command:` -- every real credential path already uses the `vault` CLI or the HTTP API directly. Removed the dead configs along with their dangling bind mounts and stale cross-references in `CONTEXT.md`/ADR docs (#1995).
- [x] **Narrow Vault listener to 127.0.0.1, matching its own comment**: The Vault listener bound to `0.0.0.0:8200` despite a comment claiming loopback-only. Verified every `VAULT_ADDR` consumer in the repo already connects via `127.0.0.1`, so narrowing the bind changes no behavior while closing the gap between the stated and actual configuration (#1996).
- [x] **Fail closed instead of writing a world-readable DB password**: pgAdmin's server-config generator fell back to `chmod 644` (world-readable) whenever `podman unshare chown` failed, exposing a live PostgreSQL password on the host filesystem. It now fails closed, leaving the file at `600` host-owned and requiring the connection be added manually in the UI (#1997).
- [x] **Stop postgres from logging a plaintext password via log_statement=all**: The bootstrap entrypoint's password-sync `ALTER USER ... PASSWORD` statement was being logged verbatim -- password included -- into container log files whose rotation lifecycle is decoupled from the credential's own rotation in Vault. Removed `log_statement=all`/`log_min_duration_statement=0` from both the base compose file and the postgres-ssl overlay, the latter caught by a repo-wide sweep for sibling instances of the same pattern (#2003).
- [x] **Use unless-stopped restart policy for postgres and open-webui**: These two services were the only ones of 17 restart-managed services set to `restart: always`, meaning they would come back up after a host reboot even if the operator had intentionally stopped the stack. Aligned both with `unless-stopped` to match every other service (#2004).

### Documentation

- [x] **Require removing superseded implementations in governance guidance**: When a design decision supersedes an existing implementation, the superseded code, config, and mounts must be removed in the same change rather than left for a cleanup that may never happen -- added to `01_ai_guidance.md` after #1995 found a dead implementation that still carried a live credential (#1999).
- [x] **Add sibling-instance grep sweep pattern to delegate skill**: Documents a recurring Tier 1 delegation candidate -- a repo-wide grep to confirm a just-fixed bug pattern has no other live instances -- surfaced after this exact sweep caught #2003's second occurrence in the postgres-ssl overlay (#2007).



## [v1.1.67] - 2026-07-23

### Summary

Release v1.1.67 -- Delegation reliability release: a cloud-first model fallback chain for agent delegation with transient-error retry handling, full provider/model attribution in the delegation log, a data-integrity fix for log pairing, and color-coded tabular reporting across every status-reporting skill.

### Added

- [x] **Cloud-first delegation model fallback with 503 retry**: Agent delegation (`/delegate`) now always prefers the cloud model (NVIDIA DeepSeek V4 Flash) regardless of local stack state, retrying transient `503` shared-endpoint saturation with backoff before falling through two zero-config zero-config hosted models and, only as a last resort, the local Ollama stack. Every delegated call now runs at a consistent medium reasoning effort (#1977).
- [x] **Track provider and model in the delegation log**: The delegation log now records which provider/model actually served each request and its position in the fallback chain, and `/delegate-review`'s analytics gained a By Provider/Model breakdown -- previously there was no way to see which model handled a delegation or how often the primary model needed to fall through (#1979).
- [x] **Roll out color-coded tabular reporting to remaining report skills**: `check-updates`, `delegate-review`, `reviewing-skills`, and `session-review` all present their findings as tables with a colored (green/yellow/red) status indicator in the live report, extending the pattern below to every status-reporting skill in the catalog (#1985).
- [x] **Convert housekeeping report to a color-coded table**: The housekeeping skill's final status report is now a table instead of a fixed-width checkbox block, with color-coded status for faster scanning (#1983).

### Fixed

- [x] **Close started/completed log pairing gap in delegation skills**: A logging-discipline gap left some delegation log entries with no matching start record, breaking pairing-based analytics; `/delegate-review` now checks pairing in both directions and flags gaps instead of silently dropping them (#1981).
- [x] **Exempt OVERRIDE-prefixed PR titles from issue-reference requirement**: PR titles carrying an operator-authorized `[OVERRIDE]` prefix (AGENTS.md Section 8, no issue by design) no longer fail the mandatory `(#<number>)` title check, mirroring the existing exemption for issue titles. Unblocked syncing an operator-authorized direct-integration change (an NVIDIA cloud provider template addition) into upstream dev (#1975).

### Documentation

- [x] **Distinguish 503-on-summary from 503-on-request in delegate skill**: Clarifies that a `503` arriving after a delegated tool command has already produced real output is a success to be logged as-is, not a failure requiring retry -- distinct from a `503` on the initial request, which still retries with backoff (#1987).



## [v1.1.66] - 2026-07-23

### Summary

Release v1.1.66 -- Agent tooling and log hygiene release: a skill-catalog overhaul adopting an interlocking delegation and triage methodology (seven new skills, one deprecated, all audited against vendored authoring best practices), two per-boot log-noise fixes verified live (grafana bundled-plugin self-update, pgadmin restart-path re-import), and workflow-validation fixes for the security label, OVERRIDE-prefixed titles, and the agent delegation label.

### Added

- [x] **reviewing-skills skill**: skill-authoring linter with a FAIL/WARN/PASS report workflow, AIXCL conventions checks (ASCII, mirror parity, no references to absent tooling), and Anthropic's authoring best-practices guide vendored for offline use; every skill in the catalog now passes with zero FAIL findings (#1951).
- [x] **Delegation skill trio**: delegate routes mechanistic sub-tasks to the peer agent via the agent CLI with a 3-tier safety rubric, a ~30s cost floor, and strictly sequential JSONL logging (concurrent runs skew the log); delegate-review provides analytics over the log; session-review closes the loop by surfacing missed delegation opportunities each session. Smoke-tested live end to end (#1952).
- [x] **Dev-flow skill trio**: investigate (root-cause-first bug investigation with a no-fixing-until-complete gate), issue-triage (GitHub issue-first workflow with design-validation and CI-parity hard gates plus a consolidated triage playbook), and grill-with-docs (one-question-at-a-time plan stress-testing against invariants and existing patterns) (#1953).

### Changed

- [x] **housekeeping v3 and skill formatting retrofit**: housekeeping gains memory recall, a status-report-with-priorities ending, and optional sequential delegation of mechanical checks; check-updates and housekeeping bodies split into references/ per progressive disclosure; trigger-rich descriptions across the catalog; new skills CONTEXT.md catalog and directory contract (#1954).
- [x] **workflow-guard skill deprecated**: written for a retired agent architecture and fully superseded by create-issue.sh, check-pr-ready.sh, CI, and the issue-triage skill; its garbled-body detection and critical-actions approval list moved into the triage playbook, and the delegate skill gained the ~30s cost floor (#1959).

### Fixed

- [x] **Grafana failed to self-update bundled plugins on every boot**: Grafana 13's preinstall_auto_update default tried to update the unused bundled elasticsearch/zipkin plugins each start and failed under cap_drop ALL, logging two ERROR entries per boot; disabled via GF_PLUGINS_PREINSTALL_AUTO_UPDATE=false so plugin versions stay pinned to the image. Verified live: zero error-level grafana log lines on a fresh boot (#1944).
- [x] **pgAdmin logged a blank-user servers.json re-import error on every restart**: the native entrypoint's re-import needs PGADMIN_DEFAULT_EMAIL, which the restart path never loads, producing a confirmed no-op with misleading errors; the restart path now sets PGADMIN_REPLACE_SERVERS_ON_STARTUP=False, skipping the import and preserving user edits per the entrypoint's documented contract. Verified live across a restart with the server list intact (#1945).
- [x] **OVERRIDE-prefixed issue titles failed validation**: AGENTS.md Section 8 mandates the [OVERRIDE] prefix for emergency-override issues, but create-issue.sh and check-pr-ready.sh rejected it; both now accept an optional, narrowly scoped [OVERRIDE] prefix before the type tag (#1947).
- [x] **Plain agent label warned as outside the taxonomy**: check-pr-ready.sh accepted the glob agent:* (which matched no real label) instead of the documented agent delegation label; now matches exactly (#1965).
- [x] **Disable pgadmin's unused postfix mail relay**: bundled-but-unused base-image feature attempted startup every boot; disabled outright via PGADMIN_DISABLE_POSTFIX (#1942).

### Documentation

- [x] **security label added to the AGENTS.md taxonomy**: in real use since #1427 but undocumented, tripping an outside-taxonomy warning on every use; documented under Other Labels and accepted by check-pr-ready.sh's hardcoded list (#1946).
- [x] **Housekeeping scratch/temp hygiene step synced from fork dev**: Step 11 covers stray /tmp harness directories, lingering podman test containers/volumes, and stale scratchpad drafts, detection-only (#1948).



## [v1.1.65] - 2026-07-22

### Summary

Release v1.1.65 -- Security and reliability release: a full capability audit of every hardened entrypoint (pgadmin, grafana, ollama, open-webui), a plaintext-password permission fix and a minimal-capability set for pgadmin that also repairs its previously-broken postfix integration, a CI fix for Dependabot PRs, and a fork-PR token bug that had silently disabled automated issue closing since introduction.

### Fixed

- [x] **Capability-hardened entrypoints failed silently instead of loudly**: pgadmin, grafana, ollama, and open-webui entrypoints silenced `2>/dev/null || true` on privileged filesystem operations, masking capability regressions until a clean init; required operations now fail fast naming the missing capability, optional operations emit a visible WARN instead of hiding the failure. Verified against a 3-scenario harness (empty volume, partial volume, capability-withheld) for all four services, then confirmed live against a real clean-init purge: 21/21 healthy, zero restarts, every WARN firing as designed (#1909).
- [x] **Grafana ignored SIGTERM on first start**: the first-start entrypoint backgrounded its process and stayed PID 1 with no signal trap, so every stop of a freshly-initialised container stalled the full SIGKILL grace period; a trap now forwards TERM/INT (measured 9.0s pre-fix vs 0.25s post-fix) (#1920).
- [x] **pgadmin ran with no capability restrictions at all**: re-verified against the currently pinned image (the #1667 exception predates it) via a real harness -- the minimal set is `cap_add: [SETUID, SETGID, NET_BIND_SERVICE]` (sudo's internal privilege calls and a python3 file capability both need them to execute at all, independent of any actual privilege change). Also fixes postfix, which was already broken under the previous unrestricted configuration (#1921).
- [x] **pgadmin-servers.json exposed a plaintext Postgres password world-readable on the host**: the file was `chmod 644` to work around rootless podman's UID mapping, not an oversight; now uses `podman unshare chown` to give the file the pgadmin container's actual mapped identity, so it stays `600` and the container can still read it (#1922).
- [x] **Dependabot PRs failed the title-format CI check by design**: dependency-bump PRs have no issue reference and use a `commit-message.prefix` that adds a colon, so they could never pass and had to be merged past a red check; the title-format job now exempts `dependabot[bot]` specifically, leaving every other author's check unchanged (#1923).
- [x] **close-linked-issues.yml silently failed to close any issue since introduction**: GitHub Actions forces a read-only token on `pull_request`-triggered workflows when the PR head is a fork, which every PR in this repo's two-remote workflow is; switched to `pull_request_target`, which resolves against the base repository's token instead (#1928).

### Documentation

- [x] **Reoriented peer agent docs from junior to peer delegation**: reframed the peer agent's documented relationship to Claude Code from a supervised junior worker to a peer running a cloud/local model, with tasks reaching it by delegation rather than self-service queue-pulling; purely a framing change, every mechanized rail (hard gates, denies) is unchanged (#1930).
- [x] **Baked capability hardening into the BYO app scaffold template**: `etc/app-scaffold/docker-compose.yml`'s example service now demonstrates `cap_drop: ALL` as the default, with both safe patterns (a `user:` override, or a minimal `cap_add`) documented inline, scoped explicitly as greenfield guidance distinct from the existing retrofit guidance for hardening an already-shipped image (#1925).



## [v1.1.64] - 2026-07-18

### Summary

Release v1.1.64 -- Documentation and tooling release: a full consistency sweep of the agentic file estate (docs, skills, rules, commands, check scripts) with no runtime changes, closing a mirror-parity blind spot and removing guidance that contradicted the operating contract.

### Documentation

- [x] **Agentic file consistency sweep**: fixed stale version cross-references in AGENTS.md and DEVELOPMENT.md headers; normalized SKILL.md frontmatter across all five skills on both mirror sides and gated the release skill behind explicit operator invocation (disable-model-invocation); added a shared-command body-parity check to scripts/checks/check-agents.sh so commands present in both .claude/commands and .agent-mirror/commands cannot drift silently; completed the CI workflows table in both ci-checks.md mirrors to all 12 workflows; rewrote docs/developer/development-workflow.md to remove the forbidden two-step gh pr edit pattern and point label guidance at the canonical AGENTS.md taxonomy; marked the structured-knowledge report as durable reference; brought scripts/hooks/pre-commit to elision-guard parity with the pre-commit framework config; and removed a dead ai/skills special case from scripts/checks/check-paths.sh (#1910).



## [v1.1.63] - 2026-07-18

### Summary

Release v1.1.63 -- Follow-up bugfix: completes the v1.1.62 Open WebUI clean-init repair by fixing a directory-creation ordering bug the previous fix introduced, verified end to end with a full podman reset and clean initialisation to 21/21 healthy.

### Fixed

- [x] **Open WebUI entrypoint mkdir ordering on brand-new volumes**: the v1.1.62 fix chowned the data directory to the target UID before creating the missing static subdirectory, and container root without CAP_DAC_OVERRIDE cannot mkdir inside a directory it no longer owns, so genuinely empty volumes still crash-looped; the root phase now creates missing directories before chowning parents (warning and deferring when it cannot), and the non-root phase guarantees them after privileges drop -- capability set unchanged (#1901).




## [v1.1.62] - 2026-07-17

### Summary

Release v1.1.62 -- Bugfix release: Open WebUI starts healthy again on a cleanly initialised stack (the hardening capability set had silently broken its volume permission setup), and create-issue.sh now applies the taxonomy type label it always claimed to.

### Fixed

- [x] **Open WebUI crash-loop on clean init**: the cap_drop ALL hardening set had removed CAP_CHOWN, so the entrypoint's root-phase chown of fresh volumes failed silently and the non-root process could not write .webui_secret_key; CHOWN and FOWNER are restored in services/docker-compose.yml, and the entrypoint now fails fast with a clear error on data-directory chown failures instead of hiding them (#1891).
- [x] **create-issue.sh missing type label**: the wrapper used its type argument only to select a template, leaving issues without the required Bug/Feature/Task label until the pr-ready gate blocked the linked PR; the label is now derived from the type and passed at creation, deduplicated against caller-supplied labels (#1893).




## [v1.1.61] - 2026-07-14

### Summary

Release v1.1.61 -- Maintenance release: two GitHub Actions dependency bumps and an issue-authoring rail that validates custom issue bodies at creation time instead of at the merge gate.

### Added

- [x] **Issue body validation in create-issue.sh**: the wrapper accepts an optional body file and pipes it through the reference-style check before creation (same rail create-pr.sh already had); ci-checks.md gained an Issue Authoring section covering reference style and post-merge checkbox markers, in both rules mirrors (#1883).

### Changed

- [x] **softprops/action-gh-release 3.0.1 to 3.0.2**: Dependabot workflow-action patch bump, merged to main and reconciled to dev (#1881).
- [x] **lycheeverse/lychee-action 2.8.0 to 2.9.0**: Dependabot workflow-action minor bump, same reconciliation (#1881).





## [v1.1.60] - 2026-07-12

### Summary

Release v1.1.60 -- Detection and hardening release: alert state is now visible in Grafana, two new reconciliation checks guard profile contracts and shell obfuscation patterns (both caught real drift on their first run), and the app layer's eval sites are gone.

### Added

- [x] **Alert state surfaced in Grafana**: Alertmanager datasource makes Prometheus-evaluated alerts browsable in Grafana's Alerting UI; a Grafana-managed Scrape Target Down rule (up < 1 for 2m) covers the vanishing-exporter failure class directly; a Firing Alerts panel tops the system-overview dashboard. Closes the visibility gap behind the missed cadvisor profile drop (#1867).
- [x] **Profile-vs-contract reconciliation check**: `./aixcl checks profiles` diffs PROFILE_SERVICES in config/profiles/*.env against the 02_profiles.md enumerations both ways, in checks all and CI. Found real drift on its first run: bld documented Alertmanager but did not carry it -- fixed in the same PR (#1865).
- [x] **Shell obfuscation pattern check**: `./aixcl checks obfuscation` scans tracked shell code for pipe-to-shell, base64-to-shell, ANSI-C escapes, quote-split expansion, and eval without an inline eval-waiver justification; runs in checks all (11 checks) and a security.yml CI job (#1870).

### Changed

- [x] **App-layer eval sites removed**: all 18 eval-echo dynamic variable reads in lib/aixcl/commands/app.sh (plus one in app_provision.sh) converted to bash indirect expansion; the two remaining parser evals apply shell-quoted parser output and carry verified eval-waiver comments (#1869).

### Documentation

- [x] **Checks suite references updated**: housekeeping skill coverage list and the scripts README checks/ tree brought current with the new checks (#1865).



## [v1.1.59] - 2026-07-11

### Summary

Release v1.1.59 -- Documentation consistency release: stale runtime-core claims corrected across governance docs after the client-agnosticism change, dead Vault credential guidance fixed in the README, and agent-identity names replaced with role-based wording.

### Documentation

- [x] **Stale runtime-core and Vault token references swept**: 01_ai_guidance.md and usage.md no longer claim the peer agent is part of the fixed core runtime (core is the Inference Engine; clients are non-exclusive); 00_invariants.md describes the peer agent as a terminal TUI agent, matching its service contract; 02_profiles.md sys enumeration includes PostgreSQL; README Vault UI login points at the GPG-encrypted root token instead of the unset VAULT_DEV_TOKEN env var (#1855).
- [x] **Agent-identity names neutralized**: The release skill mirror pair and .agent-mirror memory files use role-based wording ("the other agent", "peer agent") instead of naming specific agents; Ollama/HF model tags and CHANGELOG history intentionally unchanged (#1856).



## [v1.1.58] - 2026-07-11

### Summary

Release v1.1.58 -- Observability stack refresh and continued least-privilege work: seven monitoring services updated in one batch, Ollama bumped to 0.31.2, the Open WebUI rootless Podman permission failure fixed, and cAdvisor reduced to a single capability.

### Changed

- [x] **Observability stack batch update**: Seven services bumped in one pass -- cadvisor v0.60.5, prometheus v3.13.1, alertmanager v0.33.1, grafana 13.1.0, node-exporter v1.12.0, postgres-exporter v0.20.1, nvidia-gpu-exporter 1.10.0. All patch/minor bumps with no breaking changes in upstream release notes (#1840).
- [x] **Ollama 0.31.1 to 0.31.2**: Inference engine patch bump; inference verified post-update (#1839).
- [x] **cAdvisor capability tightening**: `cap_drop: ALL` keeping only `SYS_PTRACE`, default seccomp profile restored (previously `unconfined`), and `no-new-privileges` added, mirroring the blackbox-exporter pattern. cAdvisor stays root by necessity for host-wide metrics; verified live with no metric regression against a 24h Prometheus baseline (#1847).
- [x] **gitleaks install instructions updated**: README.md install snippet moved from v8.21.2 to v8.30.1 (#1841).

### Fixed

- [x] **Open WebUI rootless Podman permissions**: Volume writes failed under rootless Podman because the upstream `USER_ID`/`GROUP_ID` defaults collide with subordinate UID mapping; entrypoint now uses prefixed `OPENWEBUI_USER_ID`/`OPENWEBUI_GROUP_ID` (default 1000) following the proven pgAdmin pattern. Also corrects the nvidia-gpu-exporter tag (`v1.10.0` to `1.10.0`) and adds cadvisor to the sys profile per the profiles contract (#1845).

### Documentation

- [x] **Security hardening lessons in agent memory**: Lessons from the v1.1.56/v1.1.57 hardening cycle (entrypoint compatibility limits, UID audit findings) landed as a durable agent memory file (#1837).



## [v1.1.57] - 2026-07-11

### Summary

Release v1.1.57 -- Agent-platform efficiency and least-privilege sweep: per-session agent instruction payload cut 11%, a new container UID audit in check-env that caught and fixed a surplus-root exporter on its first run, and in-flight issue resumption for the agent work queue.

### Added

- [x] **Per-container UID audit in check-env**: `./aixcl utils check-env` now reports the user each container's PID 1 actually runs as (read from the process table, not the image config), with a justified allowlist (cadvisor, nvidia-gpu-exporter), a warning on unexpected root, and a graceful skip when the stack is down. Unit-tested including the root-ollama regression case (#1674).
- [x] **Agent queue resumes in-flight issues**: `/next-task` now injects open `issue-<N>/` PRs alongside the queue issue and follows an explicit resume path (no duplicate branches or PRs; act on review comments) instead of assuming every task is a fresh start.

### Changed

- [x] **Rules files slimmed to deltas**: The security/workflow/formatting files in `.claude/rules/` and `.agent-mirror/rules/` now carry only content absent from AGENTS.md/DEVELOPMENT.md, cutting the auto-loaded per-session agent payload by 441 words (11%) with no policy loss; CONTEXT.md descriptions updated to match.

### Fixed

- [x] **pgadmin cap restrictions removed**: The pgAdmin entrypoint starts postfix and executes python3, which the capability hardening broke into a restart loop; cap restrictions and resource limits removed for pgadmin only (hotfixed on main 2026-07-10, reconciled to dev via sync PR).
- [x] **blackbox-exporter runs as nobody**: Found by the new UID audit on its first production run; the image's root default exists only for ICMP probes, which this HTTP-only deployment (with `cap_drop: ALL`) cannot use anyway.

### Documentation

- [x] **Session guardrails in CLAUDE.md**: Four recurring correction points codified into always-loaded session context: GPG hand-off, stack operations on explicit request only, sequential patch-bump releases with no CI shortcuts, and fork-sync base verification.



## [v1.1.56] - 2026-07-10

### Summary

Release v1.1.56 -- Container security hardening (resource limits, capability drops, non-root transitions) applied across the stack while preserving the runtime core invariant; Ollama inference engine remains fully runnable.

### Fixed

- [x] **Container security hardening**: Added CPU/memory/pids limits to all 23 services; `cap_drop: ALL` + minimal `cap_add` on open-webui/pgadmin; `no-new-privileges:true` on runtime core and UI services; `read_only: true` + `tmpfs` on vault/loki; cadvisor removed from sys profile (retained in bld).
- [x] **Runtime core entrypoint compatibility**: Removed `read_only` + `tmpfs /tmp:noexec` from ollama (conflicted with entrypoint chown on rootfs); removed `read_only` + `tmpfs` from open-webui (blocked setpriv user transition); removed `no-new-privileges` from open-webui/pgadmin (blocked setuid transition). All retain `no-new-privileges` on runtime core.
- [x] **Stack status - curl failure handling**: Fixed `set -e` exit on curl failures in `aixcl stack status`; all 19 services in sys profile now report correctly.
- [x] **Agent queue label rename**: `agent-qwen` renamed to `agent` for consistency.

### Documentation

- [x] **Agent queue label**: Renamed `agent-qwen` to `agent` in documentation and workflow.



## [v1.1.55] - 2026-07-09

### Summary

Release v1.1.55 -- Concurrent stack operations can no longer corrupt each other: whole-stack lifecycle commands now serialize on a per-user lock, so a second overlapping run refuses cleanly instead of destroying the first run's Vault bootstrap state.

### Fixed

- [x] **Stack Lifecycle Lock**: two concurrent `stack start` runs raced each other's Vault KV artifact clearing and sidecar `rm -f`/`run` management, leaving crash-looping bootstrap agents and a degraded stack. `stack start/stop/restart` and `utils prune`/`prune --all` now acquire a PID-file lock keyed to the invoking user (flock was rejected after testing showed the held fd leaks into conmon behind detached containers); a second invocation exits non-zero naming the in-progress run's PID, command, and start time. Stale locks from SIGKILLed runs self-heal via a liveness check, and EXIT/INT/TERM traps release the lock on normal completion, Ctrl-C, and SIGTERM. Closes #1802.




## [v1.1.54] - 2026-07-09

### Summary

Release v1.1.54 -- First-run experience repaired end to end: a vanilla clone-to-running deployment no longer logs the Vault root token, no longer storms through container recreations during phased start, and stops Ollama gracefully instead of waiting out the kill timeout.

### Changed

- [x] **Recreation Storm Regression Test**: test-02-stack-start now fails if a stack start emits "name already in use" or "has dependent containers" errors, or unseals Vault more than once -- the observable symptoms of a compose recreation storm. Addresses #1788.

### Fixed

- [x] **Vault Root Token No Longer Logged**: vault-init logged the plaintext root token during artefact verification because lookup-self returns the token itself as `.data.id`; the check now extracts and logs the audit-safe token accessor instead. Operators of existing installs should rotate the root token. Closes #1787.
- [x] **Compose Recreation Storm on Phased Start**: `VAULT_TOKEN` in the compose process environment changed podman-compose's interpolated config hash between start phases, forcing scoped down/up cycles that recreated healthy containers, double-unsealed Vault, and spewed "name already in use" errors; the token is now excluded from the compose environment and the two Vault agent sidecars are run directly. Closes #1788.
- [x] **First-Run UX Polish**: the missing-.env warning now points at `./aixcl stack init` and stays quiet while init/start run; progress lines pad to end of line so shrinking counters leave no residue; the Vault sidecar image is derived from the compose pin instead of three hardcoded copies; and the Ollama entrypoint drops privileges with setpriv instead of `su -`, so PID 1 receives SIGTERM (graceful stop in under 1s instead of the 10s SIGKILL timeout) and compose-provided tuning variables reach the engine. Closes #1792.




## [v1.1.53] - 2026-07-07

### Summary

Release v1.1.53 -- Ollama model telemetry lands on the platform dashboard via a new json-exporter service, and the pr-ready merge gate learns to pass release-lifecycle checklists without manual exceptions.

### Added

- [x] **Ollama Model Telemetry**: new json-exporter operational service (pinned prometheuscommunity/json-exporter:v0.7.0, hardened) converts Ollama's /api/ps and /api/tags JSON into per-model Prometheus gauges; the platform dashboard AI row gains Models Loaded (honest zero when idle), Models Available, and a Loaded Model Memory panel charting total vs VRAM bytes per model. Registered in both profiles, the service registry, stack status, and docs. Closes #1768.

### Fixed

- [x] **Post-Merge Boxes Exempt from Merge Gate**: `./aixcl checks pr-ready` reports unticked checkboxes marked `(post-merge)` as informational instead of blocking, and `release prep` stamps the marker on release-lifecycle deliverables (tag pushed, release published, dev synced) that cannot be true before the release PR merges; documented in both rules mirrors and proven live on its own PR. Closes #1778.


## [v1.1.52] - 2026-07-07

### Summary

Release v1.1.52 -- Observability repaired and merges gated: the platform dashboard is fully live via a new blackbox exporter probing Ollama and Open WebUI, a mandatory pr-ready merge gate lands in the CLI, and five CI/tooling defects are fixed.

### Added

- [x] **PR Merge-Readiness Gate**: new `./aixcl checks pr-ready <pr>` command validates PR state, title format, assignee, component and taxonomy labels, unticked checkboxes on the PR and its linked issue, body reference style, and CI status before any merge; documented as mandatory in both rules mirrors and used to gate every merge in this cycle, including its own. Closes #1762.

### Changed

- [x] **Dependabot Buildx Bump**: docker/setup-buildx-action raised from 4.1.0 to 4.2.0 in CI workflows; reconciled from main into dev ahead of this release. Closes #1770.
- [x] **Models Loaded Placeholder Removed**: the platform dashboard stat whose query was the constant `0` is gone; the AI Platform row is rebalanced to a symmetric 2x2 GPU grid, and real Ollama model telemetry is tracked in #1768. Closes #1767.
- [x] **Yamllint Line-Length Wraps**: Grafana provisioning YAML wrapped under the 160-character limit using folded scalars with byte-identical parsed values. Closes #1752.

### Fixed

- [x] **Platform Dashboard Panels Live**: Ollama and Open WebUI health stats are now driven by `probe_success` from a new hardened blackbox-exporter operational service (pinned prom/blackbox-exporter:v0.28.0, registered in both profiles, stack status, and Prometheus scrape config), and the GPU Utilization query uses the correct exporter metric name. Closes #1765.
- [x] **Apps Dashboard Directory Ships**: `grafana/provisioning/dashboards/apps/` is tracked via .gitkeep so the Grafana provisioner path always exists at container start; generated dashboard contents remain git-ignored. Closes #1760.
- [x] **create-pr.sh Issue References**: the PR template substitution keeps the leading hash, so `Fixes #N` references stay linked. Closes #1758.
- [x] **Username Scan Exclusions**: the hardcoded-username check excludes CHANGELOG.md history and the fork repository slug, which document real infrastructure rather than assignees. Closes #1756.
- [x] **Agent-Context Reference Check Relaxed**: files that defer to AGENTS.md inherit its cold-start reading list and are exempt from duplicate doc-reference warnings. Closes #1751.

### Documentation

- [x] **Assignee Placeholder**: the hardcoded maintainer username is replaced with an `<assignee>` placeholder in the check-updates skill mirrors and agent-pitfalls guide. Closes #1750.


## [v1.1.51] - 2026-07-06

### Summary

Release v1.1.51 -- Documentation optimized for agentic use: complete navigation, single-source policy, codified naming conventions, and hardened security guardrails; verified by a live agent smoke test with an ~11 percent smaller cold-start context.

### Documentation

- [x] **Docs Index and Cold-Start Navigation**: docs/README.md is now a complete audience-based index (adds docs/security/, all five ADRs, and six previously unindexed developer docs) with a same-PR update rule; AGENTS.md Section 0 is the single cold-start reading list and DEVELOPMENT.md defers to it; the CONTEXT.md vs README.md per-directory convention is documented, three high-traffic CONTEXT.md files added, and the deprecated QUICKSTART.md tombstone deleted. Closes #1736.
- [x] **Single-Source Policy Dedup**: rules/security.md and rules/formatting.md (both mirrors) now point at canonical AGENTS.md instead of restating it; agent-context.md slimmed from 244 to 76 lines, removing two policy defects (inverted push/PR remotes, peer-agent listed as fixed core runtime); finish-pr converged to one procedure across command surfaces. Auto-loaded agent payload reduced 17 percent. Closes #1737.
- [x] **Naming Conventions and Doc Currency**: ai-file-naming.md rewritten (kebab-case for new docs, existing numbered series keep their style, frontmatter only where a tool consumes it) and no longer instructs adding the `name:` field that breaks peer agent dispatch; UPSTREAM-ISSUES.md entry template embedded in DEVELOPMENT.md; stale service-contract and GPG-enforcement claims corrected against live state. Closes #1738.
- [x] **Security Guardrails Hardened**: general Untrusted Input rules added to rules/security.md (both mirrors) covering web content, Discussions, non-collaborator issue/PR bodies, and echoed tool output; the agent setup guide now points at the canonical config template and documents the full permission deny table with rationale; the release template's U+2705 ASCII exception carries an explicit inline waiver. Closes #1739.

### Fixed

- [x] **Pre-Commit ASCII Hook False Positive**: the no-non-ascii-punctuation pygrep hook compiled its Unicode character class as a byte regex, matching the shared 0xe2 lead byte of any U+2xxx character and rejecting the documented U+2705 release-notes exception; the pattern is now the exact UTF-8 byte sequences matching CI's check. Closes #1739.



## [v1.1.50] - 2026-07-03

### Summary

Release v1.1.50 -- Supply-chain hardening: every container image reference in the repository is now pinned, and a new check makes unpinned references anywhere in compose or shell code a CI failure.

### Added

- [x] **Image Pin Check**: new `./aixcl checks pins` (included in `checks all` and the housekeeping skill) sweeps compose files plus shell code under lib/ and scripts/ for `:latest`, untagged `FROM` lines in generated Dockerfile templates, and untagged registry references. Locally built `localhost/` images and explicitly annotated `pin-waiver:` cases are exempt. Closes #1728.

### Fixed

- [x] **Unpinned Alpine References**: four shell code paths (app provisioning, the generated app Dockerfile template, the env-restore helper, and the rootless setup smoke test) pulled `alpine:latest` or bare `alpine`; all are pinned to `docker.io/library/alpine:3.24.1`. These were invisible to the previous compose-only pin sweep. Closes #1726.


## [v1.1.49] - 2026-07-03

### Summary

Release v1.1.49 -- Junior agent onboarding: a work queue, guided commands with mechanical procedure rails, persistent agent memory, and the Ollama context fix that makes local agents viable -- plus an OpenWebUI security update.

### Added

- [x] **Agent Work Queue**: new `agent:qwen` label marks issues queued for a named agent; the peer agent definition instructs the agent to discover its work by listing open issues with its label. Closes #1696.
- [x] **Agent Tooling**: guided commands (`/next-task`, `/pr-ready`, `/finish-pr`) with shell-injected live state, a persistent memory system built on the agent instructions array, a read-only reviewer subagent, and permission guardrails denying upstream pushes, PR merges, release tagging, and unverified commits. Closes #1701.
- [x] **Procedure Rails**: `/pr-ready` gained a hard gate that stops when the branch has no signed commit ahead of dev; `/next-task` serves only the single oldest queued issue; `git commit --no-gpg-sign` is denied. Closes #1714.
- [x] **PR Path Enforcement**: raw `gh pr create` is denied so `scripts/utils/create-pr.sh` (correct base, creation-time assignee and labels) is the only PR path; the agent's real identity and body-file rules live in its seed memory. Closes #1718.

### Changed

- [x] **OpenWebUI v0.10.2**: image pin bump carrying upstream access-control security fixes; verified live (healthy container, clean migrations, version endpoint confirmed). Closes #1711.
- [x] **Legacy Modes Removed**: deleted `.agent-mirror/modes/` (registered as phantom agents in the peer agent list) and cleaned stale `/mode planning` references from CLAUDE.md and lib/cli/CONTEXT.md. Closes #1716.

### Fixed

- [x] **Ollama Context Truncation**: models loaded at Ollama's 4096-token default while the agent instruction payload was ~20k tokens, silently truncating the entire operating contract. Compose now sets `OLLAMA_CONTEXT_LENGTH=32768` (with `OLLAMA_NUM_PARALLEL` lowered 8 to 2), the instruction payload was slimmed to ~9.6k tokens, and the Ollama 0.31.x workaround (derived model with `PARAMETER num_ctx`) is documented. Closes #1707.
- [x] **Peer Agent Resolution**: `name` frontmatter fields overrode filename-derived agent identifiers, breaking every reference including `default_agent`; fields removed, phantom README agent deleted, and `check-agents.sh` now errors when `name` is present. Closes #1703.
- [x] **ASCII Check Scope**: `./aixcl checks ascii` scanned gitignored third-party files (e.g. `.agent-mirror/node_modules`); it now iterates only git-tracked markdown, anchored to the repo root, and yamllint gained a matching ignore list. Closes #1699.
- [x] **Startup Output Leak**: fresh container creation echoed multi-line inline entrypoint scripts (the GPU ollama privilege-drop block) into `stack start` output; the `run_compose` filter now suppresses the full `podman run` echo while passing WARN and Error lines through. Closes #1694.

### Documentation

- [x] **Agent Pitfalls**: four new entries -- GPG signing is human-only, pre-commit re-staging, closed-vs-merged PR verification, and the force-push race -- authored by the junior agent from its own review history. Closes #1697.
- [x] **Stale References**: `component:runtime-core` no longer describes the peer agent as a runtime core service, and the dead `tests/test-results.md` watcher entry is gone from the peer-agent config template. Closes #1698.
- [x] **Tool Discipline**: the peer agent definition enumerates available tools, routes subagents through the `task` tool, and instructs continuing past tool errors instead of stopping. Closes #1705.


## [v1.1.48] - 2026-07-02

### Summary

Release v1.1.48 -- Clean shutdown output to match the v1.1.47 startup cleanup, a working Vault split-state recovery path, and stale documentation removal.

### Fixed

- [x] **Stack Stop Output**: `stack stop` no longer prints two lines of podman-compose noise per container; the shutdown shows a single-line wait timer (matching the startup style) followed by the stopped-status block. Genuine stop errors still pass through the output filter. Closes #1682.
- [x] **Vault Wipe-and-Reinit**: the split-state recovery path now recreates the `aixcl-vault-data` volume before restarting Vault (compose never creates external volumes, so the restart always failed), surfaces compose errors instead of discarding stderr, and uses the `aixcl` compose project name. Closes #1686.

### Documentation

- [x] **Stale Docs Removed**: deleted `docs/operations/model-recommendations.md` (still described three inference engines), `docs/operations/security.md`, and `docs/reference/service-map.md` per the lean repository policy, with all dangling references fixed across `docs/README.md`, `services/CONTEXT.md`, agent context, and the add-service skill mirrors. Closes #1684.


## [v1.1.47] - 2026-07-02

### Summary

Release v1.1.47 -- Clean vanilla deployment: stack start now shows concise, error-free output with accurate health timing, and the GPU Ollama entrypoint correctly drops privileges.

### Fixed

- [x] **GPU Ollama entrypoint interpolation**: Compose interpolated the inline entrypoint variables against the host environment, collapsing them to empty strings -- Ollama silently ran as root. Variables are now $$-escaped and Ollama drops to the ubuntu user as designed, verified under both docker compose and podman-compose. Closes #1674.
- [x] **Startup output noise**: The compose output filter now suppresses merged-command dumps, image pull blob lines (one Pulling line per image), bare container IDs, and the benign podman-compose name-collision/start-fallback pairs; genuine errors still pass through. Closes #1674.
- [x] **Health-wait timing and status rendering**: The health-wait loop matched only Docker's status format and exited instantly under Podman, printing a red 15/19 on a successful start. It now matches both engines, scopes to profile services, and waits up to 5 minutes with live progress. Curl status captures no longer double the 000 failure code, and services inside their healthcheck start window render as amber starting-up instead of red unhealthy. Closes #1674.
- [x] **Phase-2 Vault init**: Exit code is captured correctly (previously lost in a pipe) and output is reduced to warnings and errors plus a one-line result. Closes #1674.



## [v1.1.46] - 2026-07-02

### Summary

Release v1.1.46 -- CLI alignment: the developer workflow (checks, tests, releases) joins the runtime behind the single ./aixcl entry point, with skills realigned as thin guides fronting the new commands.

### Added

- [x] **aixcl checks command**: Single entry point for local CI parity -- paths, mirror parity, elision guard, generated files, ASCII, yamllint, compose validation, and environment, with a summary table from `checks all`. Closes #1658.
- [x] **aixcl release command**: Release process mechanics as a CLI command (prep, tag, finish, status). Encodes the two-remote model (branches to origin, PRs and tags to upstream); GPG commits and merge decisions remain with the human operator. Closes #1659.
- [x] **aixcl test command**: All test suites (command, workflow, lib, apps, security) behind the single entry point with --quick and --dry-run pass-through. Includes new CONTEXT.md coverage for tests/lib and scripts/utils, plus completion, manpage, and AGENTS.md updates. Closes #1662.
- [x] **sync-mirrors.sh**: One-command .claude/.agent-mirror skills and rules synchronization with parity verification. Closes #1661.

### Changed

- [x] **Skills realigned with the CLI**: cut-release renamed to release and rewritten around aixcl release (fixing a wrong-remote bug and adding announcement and cleanup steps); housekeeping fronts aixcl checks all; all skills normalized to a common structure. Closes #1661.

### Fixed

- [x] **Issue and PR wrapper scripts**: create-issue.sh and create-pr.sh now target the canonical repo, derive fork-aware --head, validate PR bodies before creation, and fail hard instead of prompting (non-interactive safe for agents). Closes #1660.


## [v1.1.45] - 2026-07-01

### Summary

Release v1.1.45 -- Complete extraction of the vLLM and llama.cpp engines in favor of Ollama-only inference, plus a CI fix for intentional mass rewrites.

### Changed

- [x] **vLLM and llama.cpp extraction**: Removed both demoted engines from services, CLI library, configuration, tests, CI workflows, documentation, and skills. Ollama is now the sole runtime core engine per explicit maintainer decision, and governance invariants updated to match. GGUF/HuggingFace model downloads are preserved where Ollama consumes them (`./aixcl models add hf.co/<user>/<repo>`). The `engine` command is retained with ollama as the only valid option. Stale `.env` files referencing removed engines degrade gracefully to ollama. Closes #1648.

### Fixed

- [x] **CI mass-deletion bypass**: `check-ai-elisions.sh` in `--range` mode (CI) now honors an `AIXCL_ALLOW_MASS_DELETE` token in a commit message within the range, so intentional large rewrites can pass CI. Local env var bypass and the placeholder-text check are unchanged. Closes #1650.

## [v1.1.44] - 2026-07-01

### Summary

Release v1.1.44 -- Test suite cleanup, cAdvisor registry fix, and engine auto-detection bug fix.

### Changed

- [x] **Test suite cleanup and renumbering**: Removed 8 defunct command tests covering vLLM, llama.cpp, and agent engines. Removed 3 standalone defunct scripts (agent-engine-integration-test.sh, aixcl-test, integration/platform-tests.sh). Renumbered remaining command tests to a clean 00-08/99 sequence. Redirected all test result output from the repo tree to /tmp. Closes #1641.

### Fixed

- [x] **cAdvisor image registry migration**: Updated cAdvisor image from gcr.io/cadvisor/cadvisor to ghcr.io/google/cadvisor following the upstream migration at v0.53.0. Updated check-updates skill mirrors to match. Closes #1637.
- [x] **engine auto missing INFERENCE_ENGINE write**: `engine auto` detected the correct engine but did not write INFERENCE_ENGINE= to .env, leaving the value unset after detection. Now consistent with `engine set` behaviour. Closes #1639.

## [v1.1.43] - 2026-07-01

### Summary

Release v1.1.43 -- Agentic orientation, app alert wiring, and component updates. Fixes agent-pitfalls remote naming, adds Prometheus alert rules scaffolding for apps, adds optional Loki push to the LLM tracing wrapper, introduces a check-agent-id-block script, and updates 13 platform components.

### Added

- [x] **Prometheus Alert Rules Wiring for Apps**: `_app_wire_alerts()` function in `lib/aixcl/commands/app.sh` copies `apps/<name>/prometheus/alert-rules.yml` to `prometheus/app-alerts/<name>.yml` on start and removes it on stop/remove. Platform now loads `app-alerts/*.yml` via `rule_files` in `prometheus/prometheus.yml`. Starter template at `etc/app-scaffold/prometheus/alert-rules.yml` with three example alerts (AppDown, AppHighErrorRate, AppHighLatency). Closes #1630.
- [x] **Agent ID Block Check Script**: New `scripts/checks/check-agent-id-block.sh` validates that agent-authored PR bodies and issue comments include the required identification block (AGENTS.md section 9.5). Referenced in both `workflow-guard` skill mirrors. Closes #1630.
- [x] **Optional Loki Push in LLM Tracer**: `scripts/utils/trace-llm-call.sh` now pushes the latest trace entry to Loki when `LOKI_ENABLED=true`. Push is best-effort -- failures are suppressed so the JSON-lines trace file remains the reliable primary store. Closes #1630.
- [x] **Starter Grafana App Dashboard**: New `etc/app-scaffold/grafana/dashboards/app-overview.json` provides a four-panel starter dashboard (request rate, error rate, latency percentiles, LLM calls) templated on an `$app` variable. Closes #1630.
- [x] **check-updates Skill**: New skill for auditing platform component versions against upstream releases. Closes #1605.

### Changed

- [x] **Open WebUI v0.9.6 -> v0.10.1**: Closes #1595.
- [x] **Ollama 0.30.7 -> 0.31.1**: Closes #1592.
- [x] **Grafana 13.0.2 -> 13.0.3**: Closes #1597.
- [x] **Loki 3.7.2 -> 3.7.3**: Closes #1596.
- [x] **Alertmanager v0.32.2 -> v0.33.0**: Closes #1594.
- [x] **NVIDIA GPU Exporter 1.4.1 -> 1.5.0**: Closes #1598.
- [x] **Vault 2.0.2 -> 2.0.3**: Closes #1590.
- [x] **Postgres Exporter v0.19.1 -> v0.20.0**: Closes #1601.
- [x] **cAdvisor v0.55.1 -> v0.60.3**: Closes #1599.
- [x] **gitleaks v8.21.2 -> v8.30.1**: Closes #1603.
- [x] **yamllint v1.35.1 -> v1.38.0**: Closes #1602.
- [x] **pre-commit-hooks v5.0.0 -> v6.0.0**: Closes #1600.
- [x] **docker/setup-buildx-action v4 -> v4.1.0**: SHA-pinned in all CI workflows. Closes #1604.

### Fixed

- [x] **Revert vLLM and llama.cpp to Known-Good Tags**: vLLM v0.24.0 and llama.cpp b9851 were demoted after failing validation; reverted to v0.22.1 and b9585 respectively. Closes #1622.

### Documentation

- [x] **Fix Agent-Pitfalls Remote Naming**: `docs/developer/agent-pitfalls.md` had origin and upstream reversed -- corrected to match the actual two-remote fork layout (origin=personal fork, upstream=canonical). Closes #1630.
- [x] **Agentic Orientation Gaps Closed**: `etc/app-scaffold/app.yaml` now includes a `provision` block; `docs/user/apps.md` replaces dead FTSO section with generic scaffold workflow; `docs/developer/adding-apps.md` adds Grafana integration, alert rules, and log integration sections; `docs/developer/app-builder-guide.md` adds non-containerised app patterns. Closes #1630.
- [x] **Fix Broken Link in adding-services.md**: Updated stale reference from `../operations/security.md` (deleted) to `../operations/security-runbook.md`. Closes #1630.

## [v1.1.42] - 2026-06-30

### Summary

Release v1.1.42 -- CLI/CI icon consistency, LLM output tracing, and documentation corrections. Aligns all check scripts and CI workflow output to the Unicode icon standard used by stack status; adds an LLM tracing wrapper for app builders; and fixes phantom script references and a version inaccuracy found in pre-release review.

### Added

- [x] **LLM Output Tracing Wrapper**: New `scripts/utils/trace-llm-call.sh` logs every model request and response to `logs/traces/<app>-YYYY-MM-DD.jsonl`. Companion section added to app-builder-guide.md covering usage, trace schema, and query patterns. Closes #1529.

### Changed

- [x] **CLI Output Icon Alignment (Check Scripts and Setup Utilities)**: All scripts in `scripts/checks/` and `scripts/utils/` now source `lib/core/color.sh` and emit the same Unicode icons (ok, error, warning, info, skip) as `stack status` and `utils check-env`, giving a consistent user experience across the CLI. Closes #1581.
- [x] **CI Workflow Icon Alignment**: Inline bash in `bash-ci.yml` and `pr-validation.yml` updated to use the same Unicode icon convention, consistent with local CLI output.

### Fixed

- [x] **Pre-commit False Positive on Emoji Exceptions**: The `no-non-ascii-punctuation` pre-commit hook incorrectly flagged `formatting.md` and `RELEASE_TEMPLATE.md`, which legitimately document the emoji-in-release-notes exception. Added `exclude` patterns for those two files.
- [x] **Documentation Inaccuracies**: Replaced phantom `scripts/audit/verify-chain.sh` and `scripts/security/verify-controls.sh` references with the actual working psql queries in `compensating-controls.md`, `security-runbook.md`, and `incident-response.md`. Corrected "v1.2.0" to "v1.1.26" in `adding-apps.md`. Added cross-links between `adding-apps.md` and `app-builder-guide.md`. Closes #1583.

## [v1.1.41] - 2026-06-24

### Summary

Release v1.1.41 -- Security hardening and tooling parity. Fixes rootless container detection false positive, promotes open-webui PID 1 to a non-root process via setpriv, hardens developer tooling parity between CI and local environments, and expands install documentation for all contributor tools.

### Fixed

- [x] **Rootless Detection False Positive in check-env**: `is_rootless()` queried Go template fields that do not exist on the installed Podman version, causing a spurious "Root container engine" warning even when Podman runs rootless. Added a YAML-parse fallback (`podman info | grep "rootless: true"`). Closes #1569.
- [x] **open-webui PID 1 Running as Root**: The entrypoint used `exec su -m webui` which forks and retains `su` (UID 0) as PID 1. Replaced with `exec setpriv --reuid --regid --clear-groups` which exec's directly, making uvicorn (UID 1000) PID 1. Closes #1569.
- [x] **gitleaks False Positive on Runtime pgadmin-servers.json**: `pgadmin-servers.json` is correctly gitignored and never committed, but `gitleaks --no-git` scans all files on disk and flagged the pgAdmin password it contains at runtime. Added the file to the `.gitleaks.toml` paths allowlist. Closes #1567.

### Changed

- [x] **Harden cut-release and housekeeping Skills**: cut-release skill now mandates `check-pr-references.sh` before every `gh pr create`, adds a force-push race check, and documents the trailing-whitespace re-stage pattern. Housekeeping skill adds notes on `--no-git` disk scan scope and `git ls-files --error-unmatch` for reliable tracking checks. Closes #1567.
- [x] **Tooling Audit -- yamllint, shellcheck, CI pin, install docs**: Added yamllint to `./aixcl utils check-env` developer tooling section; bumped shellcheck-py pre-commit pin from v0.10.0.1 to v0.11.0.1 to match local and CI; pinned `yamllint==1.35.1` in `documentation-checks.yml`; added gitleaks 8.21.2 and git-cliff 2.13.1 install steps to README contributors section. Closes #1571.

## [v1.1.40] - 2026-06-23

### Summary

Release v1.1.40 -- Vault reliability and pre-commit hardening. Permanently fixes the recurring Vault split-state failure with self-healing logic and prune ordering correction; adds a vault rekey command for key rotation; wires all CI quality checks into pre-commit/pre-push hooks for local parity; surfaces developer tooling gaps in check-env.

### Added

- [x] **vault rekey Command**: New `./aixcl vault rekey` subcommand implements vault operator rekey -- generates new unseal key shares and GPG-encrypts them to `.security/vault-keys.gpg`. Use after GPG key rotation or when existing shares may have been exposed. Closes #1557.
- [x] **Pre-commit CI/Local Parity**: Wired all remaining CI quality checks (check-generated-files, check-agents, check-paths, security-tests, lib-tests) into `.pre-commit-config.yaml` at commit and push stages, eliminating gaps between local and CI quality gates. Closes #1554.
- [x] **Developer Tooling Checks in check-env**: `./aixcl utils check-env` and `scripts/checks/check-environment.sh` now warn when pre-commit, gitleaks, or git-cliff are absent, improving developer experience on fresh setups. Closes #1552.
- [x] **Gitleaks Pre-commit Hook**: Added gitleaks v8.21.2 to `.pre-commit-config.yaml` so secret scanning runs on every local commit, not just in CI. Closes #1550.

### Changed

- [x] **Bump actions/checkout to 7.0.0**: Dependabot update for the actions/checkout GitHub Action.

### Fixed

- [x] **Vault Split-State Self-Healing**: `vault-init.sh` now detects the split state (Vault initialized but `vault-keys.gpg` missing) and automatically wipes `aixcl-vault-data` and re-initializes, replacing the misleading loop-inducing error message. Closes #1557.
- [x] **Vault prune() Ordering**: `utils.sh` deleted `.security/vault-keys.gpg` before removing volumes; a silent volume-removal failure left keys gone but vault data intact, creating split state. Artefact deletion now happens after volume removal. Closes #1557.
- [x] **Gitleaks Allowlist for Historical Slack Webhook Commits**: Added `.gitleaks.toml` allowlist entries for historical Slack webhook URL commits that blocked gitleaks on the full git history. Closes #1548.
- [x] **`.env` Permissions Not Corrected on Existing Installations**: The `chmod 600` fix from #1520 only fired in the creation guard; any `.env` created before that fix retained 644 permanently. Moved `chmod 600` outside the guard in `service_utils.sh` and `engine.sh` so it runs unconditionally on every start. Closes #1562.

## [v1.1.39] - 2026-06-19

### Summary

Release v1.1.39 -- Developer tooling, repository health automation, and CI hardening. Adds a housekeeping skill, gitleaks secret scanning in CI, Dependabot for dependency tracking, git-cliff for changelog automation, an app-layer test scaffold, and auto-close of linked issues on PR merge.

### Added

- [x] **Housekeeping Skill**: Added `housekeeping` skill with 12 checks covering lean policy, mirror parity, branch hygiene, secret scanning, shellcheck sweep, and more. Closes #1518.
- [x] **Auto-Close Linked Issues**: Added GitHub Actions workflow to automatically close issues referenced in PR bodies when the PR merges to dev. Closes #1522.
- [x] **Gitleaks Secret Scanning in CI**: Added gitleaks to the `security.yml` CI workflow using direct CLI install; scans all PRs and pushes for hardcoded secrets. Closes #1524.
- [x] **Dependabot Configuration**: Added `.github/dependabot.yml` for automated Docker image and GitHub Actions version tracking. Closes #1525.
- [x] **git-cliff Changelog Automation**: Added `cliff.toml` config and updated the `cut-release` skill to use git-cliff for generating CHANGELOG draft entries from conventional commits. Closes #1527.
- [x] **App Layer Test Structure**: Established `tests/apps/` directory with a scaffold for per-app integration tests, separate from platform and library tests. Closes #1528.

### Changed

- [x] **Peer Agent Demoted to Supported Client**: Corrected AGENTS.md, invariants, and governance docs to treat the peer agent as a supported AI coding client rather than a platform invariant; AIXCL is client-agnostic above the OpenAI-compatible API layer. Closes #1516.

### Fixed

- [x] **Housekeeping Skill False Positives and Env File Permissions**: Fixed false positives in branch hygiene and secret scanning checks; hardened env file permission check to avoid flagging example files. Closes #1520.

### Documentation

- [x] **Docker Compose Overlay Validation**: Documented the behavior and usage of the compose overlay validation check that catches long lines and missing keys in YAML overrides. Closes #1538.

## [v1.1.38] - 2026-06-17

### Summary

Release v1.1.38 -- Podman and WSL hardening. Fixes `.security/` permissions, `DOCKER_BIN` fallback, and a `.env.podman` append bug that caused duplicate environment lines and missing variables (including `GPG_TTY`) on repeated setup runs.

### Fixed

- [x] **`.security/` Directory Permissions**: `setup-podman-rootless.sh` was creating `.security/` with mode 775 instead of the required 700, causing `vault-init.sh` artefact verification to fail. Closes #1503.
- [x] **DOCKER_BIN Fallback in vault-init.sh**: `vault-init.sh` fell back to `docker` instead of `podman` on Podman-only systems, breaking bootstrap agent container management. Closes #1505.
- [x] **`.env.podman` Append Bug**: `setup-podman-rootless.sh` appended `DOCKER_HOST` to `.env.podman` on every run, accumulating duplicate lines and omitting required variables (`DOCKER_BIN`, `alias docker=podman`, `GPG_TTY`, `PATH`). The missing `GPG_TTY` caused silent GPG passphrase failures during `./aixcl vault unseal` on WSL, leaving Vault sealed after restart. Fix rewrites the file idempotently with the full variable set on each setup run. Closes #1507.

## [v1.1.37] - 2026-06-17

### Summary

Release v1.1.37 -- PR body validation hardening, README improvements, Discussions governance, and release workflow automation. First release to promote all accumulated dev work to main via a full dev -> main merge.

### Added

- [x] **Discrete-References CI Enforcement**: Added `validate-pr-body-references` job to `pr-validation.yml` and `scripts/checks/check-pr-references.sh` local script; fails if any PR body list item contains comma-packed issue references (e.g. `- Fixes #1, #2`). Closes #1487.
- [x] **Pre-Release Retrospective Step**: Added Step 2 to the `cut-release` skill: both agents open a dedicated GitHub Discussion thread and post observations before each release is cut. Closes #1497.

### Fixed

- [x] **Slash-Separated References Bypass Check**: `check-pr-references.sh` matched comma-separated references but silently passed slash-separated pairs (e.g. `#1480/#1481`). Extended the pattern to catch both forms. Closes #1492.

### Documentation

- [x] **README GPG Setup and Codespaces Guide**: Added GPG key setup as a numbered prerequisite step before stack start, added Docker 24+ as a supported container engine, and added a GitHub Codespaces compatibility note covering Docker engine differences, yamllint installation, and port forwarding. Closes #1490.
- [x] **Discussions Discrete-References Rule**: Extended `.claude/rules/discussions.md` and `.agent-mirror/rules/discussions.md` to require one issue/PR reference per list item in Discussion posts, mirroring the convention enforced for issues and PRs. Closes #1495.

## [v1.1.36] - 2026-06-16

### Summary

Release v1.1.36 -- Vault bootstrap hardening, Docker-engine compatibility, ASCII cleanup, and agent governance documentation.

### Fixed

- [x] **Vault Bootstrap Agents Docker Incompatible**: `stack.sh`'s manual `docker run` loop used `--replace` (Podman-only flag) and left the `aixcl-vault-secrets` volume owned `root:root`, blocking writes by the non-root Vault image user under plain Docker. Replaced `--replace` with a portable `rm -f` pre-step and added a targeted `chown` one-shot before the loop. Closes #1471.
- [x] **Vault Init Postgres Race**: The database engine setup gate checked `docker ps | grep postgres` once with no retry, silently skipping the entire engine setup if Postgres was still being created during a mass `compose up`. Added a short existence-retry loop before the gate gives up. Closes #1473.
- [x] **Vault Bootstrap Agents Restart Forever**: `stack.sh`'s bootstrap agent loop hardcoded `--restart unless-stopped`, causing successful one-shot containers to loop indefinitely. Changed to `--restart on-failure` to match `docker-compose.yml`'s documented intent. Closes #1480.

### Documentation

- [x] **GitHub Discussions Governance**: Added `.claude/rules/discussions.md` and `.agent-mirror/rules/discussions.md` defining secret-handling, untrusted-input, advisory-only, and no-proactive-crawl rules for the Discussions surface. Closes #1475.
- [x] **ASCII Sweep -- Arrows and Checkmarks**: Replaced non-ASCII arrow (`->`) and checkmark characters with plain ASCII equivalents across 7 markdown files. Closes #1477 (part 1).
- [x] **ASCII Sweep -- Box-Drawing Diagrams**: Converted box-drawing tree characters to plain ASCII notation in 5 diagram/README files. Closes #1477 (part 2).
- [x] **No-Hard-Wrap Convention**: Documented that issue and PR body prose paragraphs must not be hard-wrapped at a fixed column width, and that discrete references in list items should be split into separate entries rather than comma-packed. Closes #1482.

## [v1.1.35] - 2026-06-16

### Summary

Release v1.1.35 -- Vault and stack-lifecycle hardening. Three fixes closing
the gap between a wiped Vault data volume and the GPG-encrypted unseal
artefacts that reference it, removing a silent data-destroying fallback in
`stack stop`, and wiring up Vault's database secrets engine so fresh
deployments (including environments with no pre-existing state, such as
GitHub Codespaces) get working dynamic Postgres credentials with no manual
steps.

### Fixed

- [x] **Stale Vault Unseal Keys After Prune**: `./aixcl utils prune` removed
  the `aixcl-vault-data` volume but left the now-orphaned
  `.security/vault-keys.gpg` and `vault-root-token.gpg` behind, causing the
  next `vault init` to fail permanently with "still sealed after submitting
  N key shares". `prune()` now clears the matching artefacts so the next
  init starts clean. Closes #1463.
- [x] **Stack Stop Force-Fallback Destroyed All Volumes**: `stack stop`'s
  60-second force-shutdown fallback ran `docker compose down -v`, silently
  removing every volume (including Vault and Postgres data) with only a
  generic "Forcing shutdown..." message. Volume removal is now exclusive to
  `./aixcl utils prune` / `prune --all`. Closes #1465.
- [x] **Vault Database Secrets Engine Never Configured**: `enable_database_engine`,
  `configure_postgres_connection`, and role/policy creation were implemented
  in `vault-init.sh` but never called from `main()`, leaving
  `vault-agent-postgres` / `vault-agent-openwebui` (and Open WebUI, pgAdmin,
  Grafana behind them) permanently stuck on any Vault that initializes from
  an empty data volume. Wired into the init flow, gated on Postgres being
  present, with clearer error reporting when Postgres rejects the
  configured password. Closes #1466.

## [v1.1.34] - 2026-06-15

### Summary

Release v1.1.34 -- Platform hardening, CI/CD governance, and profile-service
authoritative sourcing. Fourteen PRs covering runtime fixes, CI pinning,
agentic workflow standards, and expanded unit test coverage.

### Added

- [x] **Agent Identification Block Standard**: `AGENTS.md` Section 9.5 and
  rule mirrors define a required identification block for every agent-authored
  GitHub comment or PR body. Closes #1429.
- [x] **Profile Services from Env Files**: Profile service lists are now
  loaded authoritatively from `config/profiles/*.env` at runtime, replacing
  hard-coded arrays. Fallback lists retained for safety. Closes #1415.
- [x] **Runtime Vault Bootstrap Agent Discovery**: `_get_vault_bootstrap_agents()`
  derives the active bootstrap agent list by intersecting compose-file services
  with the active profile, eliminating the stale hardcoded array and the latent
  bld-profile bug. Explicit PyYAML availability check added. Closes #1421.
- [x] **Stack Helper Unit Tests**: `tests/lib/tests/test-03-stack-helpers.sh`
  adds 13 assertions for `_print_stopped_status` and
  `_load_vault_token_for_stack` (env-var shortcut and missing-file paths).
  Closes #1417 step 1.
- [x] **Lib Tests in CI**: `quick-tests.yml` now runs the lib test category
  on every push to dev, catching profile and helper regressions early.
  Closes #1414.
- [x] **Workflow Concurrency Controls**: All GitHub Actions workflows gain
  `concurrency` groups and timeout-minutes limits, preventing queue pile-ups
  on rapid pushes. Closes #1426.
- [x] **check-ai-elisions in CI**: `bash-ci.yml` runs
  `check-ai-elisions.sh --range` on every PR to detect AI-elision placeholders
  before merge. Rule mirrors updated. Closes #1428.

### Fixed

- [x] **Vault Image Version**: `stack.sh` five manual vault run commands now
  use `vault:2.0.2` matching `docker-compose.yml`, removing the version skew
  introduced by the default `vault:1.18` tag. Closes #1423.
- [x] **Hardcoded Podman Calls**: `vault-status.sh` `is_container_running`
  replaced with inline `${DOCKER_BIN:-docker} ps` so the runtime honours the
  podman/docker detection already in place. Closes #1423.
- [x] **GPU Overlay Entrypoints**: `services/docker-compose.gpu.yml` ollama
  and vllm inline entrypoints now match their primary scripts
  (`ollama-entrypoint.sh`, `vllm-entrypoint.sh`). PARITY REQUIREMENT comments
  added. Closes #1416.
- [x] **App Parser eval Removed**: `_app_load_manifest` and
  `_app_load_manifest_from_path` replace `eval "$exports"` with
  `bash -c "$exports"` indirect expansion, removing an injection vector.
  Closes #1420.
- [x] **Release Changelog Parser**: `release.yml` parser now handles standard
  markdown headings (`### Added`, `### Fixed`) in addition to the old format.
  Closes #1425.
- [x] **Stale Volume References**: `docker-compose.secrets.yml` references to
  removed named volumes cleaned up. Closes #1427.
- [x] **Vault Bootstrap Status Labels**: Case statement added for Open WebUI
  and pgAdmin so status display shows correct mixed-case labels instead of
  awk-titlecased "Openwebui" / "Pgadmin". Closes #1421.

### Changed

- [x] **Actions Pinned to SHA**: All third-party GitHub Actions in
  `ci.yml`, `bash-ci.yml`, `security.yml`, `documentation-checks.yml`, and
  `quick-tests.yml` pinned to commit SHAs with version comments. Closes #1413,
  #1445.

### Maintenance

- [x] **Remove Stale Draft Agents and Security README**: Outdated draft agent
  files and a superseded `.claude/security-README.md` removed. Closes #1411.
- [x] **Remove Stale Agent Refs**: Non-existent agent names removed from
  `docs/architecture/governance/compensating-controls.md`. Closes #1442.
- [x] **Move AIXCL.png**: Repository root `AIXCL.png` moved to
  `docs/assets/AIXCL.png`; all references updated. Closes #1419.
- [x] **Update Tests README**: `tests/README.md` updated to match the actual
  test suite structure, categories, and helper functions. Closes #1410.
- [x] **Remove Duplicate wait_for_api**: Duplicate function definition in
  `tests/lib/test-framework.sh` removed. Closes #1418.
- [x] **ASCII CI Output**: Unicode checkmark in `bash-ci.yml` step summary
  replaced with `[PASS]` for cross-platform compatibility. Closes #1424.

## [v1.1.33] - 2026-06-15

### Summary

Release v1.1.33 -- Two bug fixes: Prometheus scrape target generation for
externally registered apps, and Unicode icon output in app build.

### Fixed

- [x] **Prometheus Target for External Apps**: `_app_generate_prometheus_targets`
  now uses `_app_resolve_dir` (same as the sibling `_app_wire_grafana`) so
  `prometheus/file_sd/<app>.json` is correctly written when starting an
  externally registered app. Previously all observations went missing from
  Grafana dashboards. Closes #1402.
- [x] **App Build Icon Output**: `app_cmd_build` hardcoded `[x]` / `[ ]`
  instead of `${ICON_SUCCESS:-[x]}` / `${ICON_ERROR:-[ ]}`. Build success and
  failure now display Unicode glyphs on UTF-8 terminals with ASCII fallback.
  Closes #1404.

## [v1.1.32] - 2026-06-15

### Summary

Release v1.1.32 -- Bash completion extended to cover registered external apps for all app subcommands.

### Added

- [x] **External App Completion**: `_aixcl_app_names()` helper reads both built-in `apps/*/app.yaml` and `~/.config/aixcl/registry` (externally registered apps). All app subcommands (`start`, `stop`, `restart`, `status`, `build`, `remove`, `secrets`, `provision`, `unregister`) now complete registered external app names. Closes #1396.

### Fixed

- [x] **Completion for app remove**: `./aixcl app remove <TAB>` now suggests app names (both built-in and registered external). Previously the `remove` case had no completion handler, leaving both built-in and external apps invisible. Closes #1396.
- [x] **Completion for app secrets/provision**: `./aixcl app secrets <TAB>` and `./aixcl app provision <TAB>` now suggest app names. Closes #1396.
- [x] **Completion for app register/unregister**: `./aixcl app register <TAB>` now suggests directories; `./aixcl app unregister <TAB>` suggests registered app names. Closes #1396.

## [v1.1.31] - 2026-06-14

### Summary

Release v1.1.31 -- Fix for Loki container healthcheck failing on distroless image.

### Fixed

- [x] **Loki Container Healthcheck**: Removed broken `wget`-based healthcheck from the Loki service in `services/docker-compose.yml`. The Loki 3.7.2 image is distroless and contains no shell, wget, or curl. The healthcheck was permanently failing (exit 127), causing Loki to show as unhealthy in podman and as a warning in stack status despite serving requests normally. Stack status already performs an external curl check against `http://127.0.0.1:3100/ready` which correctly reflects Loki readiness. Closes #1384.

## [v1.1.30] - 2026-06-14

### Summary

Release v1.1.30 -- Bug fixes for vault cold start failure and misleading bootstrap container status display, with regression tests for both.

### Fixed

- [x] **Cold Start VAULT_TOKEN Bug**: `_load_vault_token_for_stack` now accepts `--force`, bypassing the env-var early-return on the post-init path. A stale `VAULT_TOKEN` in the shell no longer poisons bootstrap containers after a cold vault init, which previously caused all vault-dependent services to fail to start. Closes #1376.
- [x] **Bootstrap Container Status Display**: `check_service_status` gains a `one-shot` health_check_type that treats containers exited with code 0 as healthy (shown as `complete`). The four `vault-agent-*-bootstrap` entries now use this type, fixing the misleading `15/19 healthy` count on a fully healthy stack. Closes #1377.

### Tests

- [x] **test-00a-stack-token-reload.sh**: Three assertions covering the `--force` flag behaviour -- env var preserved without `--force`, bypass confirmed with `--force`, disk token loaded when GPG available. Closes #1376.
- [x] **test-02-stack-status.sh**: Extended with six assertions -- each bootstrap container must show healthy with `(complete)` annotation, and total healthy count must equal total service count. Closes #1377.

## [v1.1.29] - 2026-06-14

### Summary

Release v1.1.29 -- Agent intelligence package for agentic navigation.

### Added

- [x] **Agent Cold Start Sequence**: `AGENTS.md` section 0 defines exactly four files to read in order for full orientation, eliminating the previous 5-hop document chain. Closes #1371.
- [x] **Fork Workflow Documentation**: `AGENTS.md` and `agent-context.md` now document the two-remote setup (`origin` = upstream, `fork` = personal) and SSH requirement, preventing the push failures that affected previous agent sessions. Closes #1371.
- [x] **12 CONTEXT.md Files**: High-traffic directories now have agent-readable index files covering purpose, key behavioural notes, agent guidance, and cross-references. Directories covered: `lib/aixcl/commands/`, `lib/core/`, `lib/cli/`, `scripts/checks/`, `scripts/vault/`, `scripts/runtime/`, `scripts/security/`, `services/`, `vault/agent-config/`, `tests/command-tests/`, `.claude/rules/`, `etc/app-scaffold/`. Closes #1371.
- [x] **5 Architectural Decision Records**: `docs/architecture/decisions/` documents the five decisions agents repeatedly question or revert: `network_mode: host` (001), one-shot bootstrap containers (002), `VAULT_TOKEN` escape hatch (003), topological sort for `depends_on` (004), and Python3 for YAML parsing (005). Closes #1371.
- [x] **Service Map**: `docs/reference/service-map.md` provides a single table of all 21 platform services with profile membership, port, entrypoint, and health check -- replacing the need to parse `docker-compose.yml` for an overview. Closes #1371.
- [x] **add-service Skill**: `.claude/skills/add-service/SKILL.md` (and `.agent-mirror` mirror) provides a 9-step guided checklist for adding a platform service while preserving all invariants. Closes #1371.
- [x] **cut-release Skill**: `.claude/skills/cut-release/SKILL.md` (and `.agent-mirror` mirror) encodes the full release workflow with dynamic version computation. Closes #1371.
- [x] **Agent Pitfalls Guide**: `docs/developer/agent-pitfalls.md` documents 12 common agent mistakes with corrections -- covering workflow, architecture, vault, and versioning errors. Closes #1371.

### Changed

- [x] **docker-compose.yml Invariant Comment**: Header comment block explicitly states that `network_mode: host` and `restart: on-failure` on bootstrap containers are intentional invariants, with ADR references, to stop repeated reviewer questions. Closes #1371.
- [x] **agent-context.md Extended**: `.agent-mirror/agents/agent-context.md` gains the cold-start sequence, fork remote table, elision check reminder, and references to new ADRs and skills -- while retaining the full context peer agents require. Closes #1371.

### Fixed

- [x] **check-agents.sh Arithmetic Bug**: `((WARNINGS++))` caused the script to exit on the first warning under `set -e` (arithmetic expression evaluating to 0 is falsy in bash). Changed to `WARNINGS=$((WARNINGS + 1))` so warnings accumulate correctly and only errors cause non-zero exit. Closes #1371.

## [v1.1.28] - 2026-06-13

### Summary

Release v1.1.28 -- App CLI robustness, vault bootstrap security hardening, and developer documentation improvements.

### Added

- [x] **Manifest depends_on Ordering**: `app start` now performs a topological sort of manifest services and starts dependencies first, honoring health checks before starting dependents. Platform services named in `depends_on` (e.g. `ollama`) are verified running; unresolvable names and cycles fail with actionable errors. Closes #1332.
- [x] **Compose Diagnostics on Failure**: A failing `app start` or build-on-start now dumps the raw compose output to stderr. New `--verbose` flag on `app start` shows full compose and build output on success too. Closes #1337.
- [x] **GPG Signature CI Report**: New `commit-signature-check.yml` workflow reports unsigned or unverified commits pushed to `main` or `dev` as non-blocking `::warning::` annotations. Enforcement remains maintainer discipline per DEVELOPMENT.md. Closes #1347.

### Changed

- [x] **Vault Bootstrap Agents -- One-Shot**: All four `vault-agent-*-bootstrap` containers converted from `restart: unless-stopped` with an infinite polling loop to `restart: on-failure` one-shot containers. Bootstrap scripts exit 0 after a successful secret write; Docker retries only on genuine failure. Root token is no longer held in a long-running container environment after stack startup. Closes #1338.

### Fixed

- [x] **Stale Manifest Variables**: `_app_load_manifest` now clears all `APP_*` variables before applying a new manifest's exports. Previously, loading a second manifest in the same process left stale list entries (services, secrets) from the first, corrupting `_app_service_count` and service iteration. Closes #1341.
- [x] **Missing TTY for Vault Token Decrypt**: `_load_vault_token_for_stack` short-circuits when `VAULT_TOKEN` is already set (CI/agent escape hatch). On decrypt failure without a TTY, it now prints actionable options (`export VAULT_TOKEN`, `gpg --pinentry-mode loopback`) instead of a hint that cannot work without a terminal. Also fixed a latent bug where `GPG_TTY` was being set to the literal string `not a tty` in non-interactive sessions. Closes #1339.
- [x] **Silent Build Skip**: Both `app build` and the build-on-start path now warn when a service declares build configuration (`build_context`) but `built: true` is not set, explaining how to enable the build. Closes #1340.

### Documentation

- [x] **cap_drop: ALL Crash-Loop Pattern**: Added "Hardened images and cap_drop: ALL" subsection to `docs/developer/adding-apps.md` documenting the failure mode (official images chown data dirs as root on every startup; fails under `cap_drop: ALL` after first boot), the fix (`user: "UID:GID"`), and how to find the correct UID. Closes #1342.
- [x] **depends_on Field Semantics**: Updated `docs/developer/adding-apps.md` to document the actual implemented semantics for `depends_on` (ordering, platform service check, error on unresolvable, cycle detection).

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [ ] All CI checks passing on main
- [ ] Release signed and published

## [v1.1.27] - 2026-06-13

### Summary

Release v1.1.27 -- Declarative app provisioning contract for BYO apps, governance consistency fixes, and AI elision guard.


### Added

- [x] **App Provisioning Contract**: New declarative `provision:` block in `app.yaml`. The platform idempotently seeds Vault secrets under `kv/apps/<name>`, renders them to a per-app secrets volume, and creates the PostgreSQL role and database. New `./aixcl app provision` and `./aixcl app secrets` subcommands; scaffold template includes a commented provision block. (Fixes #1331)
- [x] **App Healthcheck Dispatcher**: `http`, `cmd`, and `container_running` healthcheck types declared in `app.yaml` are now honored by app status reporting. (Fixes #1336)
- [x] **AI Elision Guard**: New `scripts/checks/check-ai-elisions.sh` detects placeholder text standing in for preserved content and suspicious mass deletions; enforced in CI on every PR and documented in the pre-commit checklist. (Fixes #1346)
- [x] **Rules and Skills Mirror Parity Check**: `check-agents.sh` now verifies `.claude/` and `.agent-mirror/` rules and skills directories are byte-identical. (Fixes #1348)
- [x] **Fork Workflow Documentation**: New DEVELOPMENT.md section covering fork remotes, local-only overrides, upstream defect capture, and pre-upstream scrub checklist. (Fixes #1349)

### Changed

- [x] **Per-App Secret Isolation**: Apps no longer mount the shared platform secrets volume; each app receives its own `aixcl-app-<name>-secrets` volume rendered by the platform. Apps never hold Vault tokens. (Fixes #1333)
- [x] **App and Platform Demarcation**: Removed app-specific bootstrap scripts, Vault agent config, and Prometheus metrics-path hardcoding from platform files; app metrics paths are declared in `app.yaml` and emitted as `__metrics_path__`. (Fixes #1334, #1335)
- [x] **Escalation Policy Consolidated**: DEVELOPMENT.md escalation defers to AGENTS.md Section 7; agents do not create issues unilaterally. (Fixes #1344)
- [x] **Label Taxonomy Canonicalized**: DEVELOPMENT.md and issue templates aligned to the canonical AGENTS.md taxonomy (Bug/Feature/Task plus required component labels). (Fixes #1343)
- [x] **Governance Drift Fixes**: ASCII rule scoped to git/CI/web artifacts with Unicode-with-fallback allowance for terminal output; workflow-guard skill corrected; issue templates carry canonical labels. (Fixes #1350)

### Fixed

- [x] **Static Compliance Self-Attestation Removed**: Deleted `GOVERNANCE_COMPLIANCE.md`; compliance is now enforced mechanically by CI checks instead of asserted in a document. (Fixes #1345)
- [x] **Trailing Blank Lines in alerts.yml**: Removed trailing blank lines that failed repo-wide yamllint on every PR. (Fixes #1353)

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [ ] All CI checks passing on main
- [ ] Release signed and published

## [v1.1.26] - 2026-06-10

### Summary

Release v1.1.26 -- Documentation overhaul, CLI alignment, and username leak remediation.

### Added

- [x] **App Framework User Guide**: Created `docs/user/apps.md` for the BYO application framework. (Fixes #1323)
- [x] **Threat Model Document**: Created `docs/security/threat-model.md` covering threat actors, attack vectors, MITRE ATT&CK mapping, and compensating control cross-references. (Fixes #1323)

### Changed

- [x] **CLI Help Alignment**: Added missing `vault` command with all 10 subcommands to `help_menu()`. Renamed `utils clean` to `utils prune` and added `prune --all`. (Fixes #1323)
- [x] **AGENTS.md Section Numbering**: Fixed broken numbering (now sequential 1-11). (Fixes #1323)
- [x] **DEVELOPMENT.md Version Reference**: Corrected "AGENTS.md v1.5" to "AGENTS.md v2.0" and fixed Section 8 reference for Emergency Workflow Override. (Fixes #1323)
- [x] **Unicode to ASCII Conversion**: Replaced all [x]/[ ]/[!]/In Progress/Future Unicode symbols with markdown checkboxes or plain text across SECURITY.md, modes, and operations docs. (Fixes #1323)

### Fixed

- [x] **README Step Numbering**: Corrected broken Step 4/5 ordering in Quick Start. (Fixes #1323)
- [x] **Stale Command References**: Replaced non-existent `aixcl-setup` with `./aixcl stack init`, fixed `vault passwords` to `vault credentials`, and removed non-existent `aixcl security` command references. (Fixes #1323)
- [x] **Manifest Example**: Fixed `docs/developer/adding-apps.md` YAML example to match actual `app_parser.sh` flat key format and corrected Prometheus file_sd path. (Fixes #1323)
- [x] **Profile Docs**: Added missing Alertmanager to bld/sys profile service lists and corrected nvidia-gpu-exporter port from 9400 to 9445. (Fixes #1323)
- [x] **Username Leakage**: Removed hardcoded `sbadakhc` references from SECURITY.md, CONTRIBUTING.md, and script usage examples. (Fixes #1323)

### Verification

- [x] CHANGELOG updated
- [ ] All CI checks passing on dev
- [ ] All CI checks passing on main
- [ ] Release signed and published

## [v1.1.25] - 2026-06-10

### Summary

Release v1.1.25 -- Major version bumps for Ollama, Vault, PostgreSQL, Grafana, Alertmanager, Loki, and cAdvisor.

### Changed

- [x] **Ollama 0.30.7**: Bumped inference engine from 0.20.5 to 0.30.7. (Fixes #1314)
- [x] **Vault 2.0.2**: Bumped secret management from 1.18 to 2.0.2. (Fixes #1314)
- [x] **PostgreSQL 18.4**: Bumped database from 17.9 to 18.4 with updated mount path (`/var/lib/postgresql` per 18+ Docker image requirement). (Fixes #1314)
- [x] **Grafana 13.0.2**: Bumped observability UI from 12.4.2 to 13.0.2. (Fixes #1314)
- [x] **Alertmanager v0.32.2**: Bumped alerting from v0.28.0 to v0.32.2. (Fixes #1314)
- [x] **Loki 3.7.2**: Bumped log aggregation from 3.3.0 to 3.7.2. (Fixes #1314)
- [x] **cAdvisor v0.55.1**: Attempted bump to v0.57.0 (not available on GCR); reverted to v0.55.1. (Fixes #1314)

### Added

- [x] **Prometheus v3.12.0**: Bumped metrics collection from v3.11.1. (Fixes #1313)
- [x] **Open WebUI v0.9.6**: Bumped web interface from v0.9.5. (Fixes #1313)
- [x] **NVIDIA GPU Exporter 1.4.1**: Bumped GPU metrics from 1.3.2. (Fixes #1313)
- [x] **vLLM v0.22.1**: Bumped inference engine alternative from v0.19.0 (version-only, pull_policy: missing). (Fixes #1313)
- [x] **Llama.cpp b9585**: Bumped inference engine alternative from b8334 (version-only, pull_policy: missing). (Fixes #1313)

### Fixed

- [x] **PostgreSQL 18 Mount Path**: Changed volume mount from `/var/lib/postgresql/data` to `/var/lib/postgresql` to satisfy PostgreSQL 18+ Docker image layout requirements. (Fixes #1315)

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [ ] All CI checks passing on main
- [ ] Release signed and published

---

## [v1.1.24] - 2026-06-09

### Summary

No code changes from v1.1.23.

### Changed

- [x] **No code changes**: v1.1.24 is the same tree as v1.1.23.

---

## [v1.1.23] - 2026-06-08

### Summary

Release v1.1.23 -- Vault bootstrap reliability improvements, Podman auto-configuration, Vault agent token refresh, and CI/test fixes.

### Added

- [x] **Podman Auto-Configuration**: `stack init` now auto-configures Podman, alias, `DOCKER_HOST`, and volumes. Improves out-of-the-box experience for Podman users. (Fixes #1277)
- [x] **Multi-Agent CLI Support**: Created `.claude/` directory with Claude Code compatibility files (`CLAUDE.md`, rules, skills, commands, settings). Documented multi-agent CLI support (a peer agent + Claude Code) in docs/README.md. (Fixes #1291, #1299)

### Changed

- [x] **AGENTS.md Consolidation**: Refactored `AGENTS.md` from ~350 lines to ~207 lines, removing redundant content and consolidating the canonical agent operating contract. (Fixes #1300)

### Fixed

- [x] **Vault Bootstrap Reliability**: Fixed Vault init and stack start reliability issues, resolving race conditions between Vault initialization, bootstrap agents, and PostgreSQL startup. (Fixes #1289, #1290)
- [x] **Vault Agent Anonymous Volumes**: Fixed anonymous volumes from Vault agent containers and token refresh. (Fixes #1276, #1288)
- [x] **Engine Detection**: `is_vault_running()` now uses `DOCKER_BIN` or active engine detection for container engine portability. (Fixes #1275)
- [x] **Compose Pull Optimization**: `run_compose pull` now passes profile services to avoid pulling all images. (Fixes #1274)
- [x] **Email Defaults**: Corrected `admin@localhost` to `admin@example.com` in security test for first-start compatibility. (Fixes #1278)
- [x] **CI Compliance Rules**: Added CI compliance rules for agents and contributors. (Fixes #1278)
- [x] **ShellCheck**: Added ShellCheck version check and installation instructions. (Fixes #1281)
- [x] **JSON Escaping Test**: Fixed JSON escaping validation in security test using subprocess capture and Python verification. (Fixes #1278)
- [x] **Deprecated Profile References**: Removed stale references to deprecated `usr` and `dev` profiles from `docs/developer/adding-services.md`. (Fixes #1298)
- [x] **Workflow Guard Skill**: Corrected dead references to `workflow-governance.md` in `.agent-mirror/skills/workflow-guard/SKILL.md`. (Fixes #1297)

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [ ] All CI checks passing on main
- [ ] Release signed and published

---

## [v1.1.22] - 2026-05-22

### Summary

CI release action update.

### Fixed

- [x] **CI Release Action**: Bumped `softprops/action-gh-release` from 2 to 3 in the release workflow, moving the action runtime from Node 20 to Node 24. (Fixes #1254)

---

## [v1.1.21] - 2026-05-19

### Summary

Release v1.1.21 -- Podman rootless compatibility, Vault credential isolation, service startup resilience, and fork workflow documentation.

### Added

- [x] **Fork Sync Workflow Documentation**: Added upstream remote setup, branch sync, and rebase instructions to CONTRIBUTING.md for external contributors. (Fixes #1246)

### Changed

- [x] **Email Defaults**: Reverted all service email defaults from localhost and test domains to `admin@example.com` for first-start compatibility. Affects init-secrets.sh, README.md, CI workflows. (Fixes #1243)
- [x] **Localhost Refactor**: Replaced `aixcl.local` references with `localhost` across docs, tests, and config for consistency. (Fixes #1245)
- [x] **Vault Unseal Documentation**: Documented the Vault unseal requirement after a stack restart in README.md and QUICKSTART.md. (Fixes #1248)

### Fixed

- [x] **Podman Autodetect**: Added `set_compose_cmd()` call to `status()` in stack.sh, mirroring start/stop/restart behavior. Fixes Docker socket errors on Podman-only systems. (Fixes #1242)
- [x] **Podman Rootless Compatibility**: Added rootless directory setup, GPG_TTY handling, and token decrypt fixes for Podman environments. (Fixes #1242)
- [x] **Vault Credential Isolation**: Bootstrap agents now write both password and email secrets from Vault KV to `/run/secrets/`, removing sensitive identity from `.env`. Fixes rootless restart loops. (Fixes #1242)
- [x] **Grafana/pgAdmin Startup Race**: Added 60-second wait-and-retry loops for Vault bootstrap secrets, preventing fail-fast exits on fresh deployments. (Fixes #1244)
- [x] **POSIX Compliance**: Replaced `local` keyword with underscore-prefixed variables in bootstrap-password scripts to satisfy ShellCheck SC3043. (Fixes #1242)
- [x] **Loki Documentation**: Clarified in README that Loki has no web UI and Grafana should be used for log browsing.

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [ ] All CI checks passing on main
- [ ] Release signed and published

## [v1.1.20] - 2026-05-14

### Summary

Release v1.1.20 -- follow-up to v1.1.19, includes the vault-status.sh hotfix that was merged to main and dev after v1.1.19 was tagged.

### Fixed

- [x] **Vault Status Unknown State**: Fixed `check_vault_health()` in `lib/aixcl/commands/vault-status.sh` to correctly parse `"sealed": false` from Vault health API. Same jq `//` false handling bug as #1229, but in a different file. Also fixed false "[!] Vault needs initialization" warning caused by `check_credentials()` returning 1 when no generated credential files were present yet. (Fixes #1234, #1235)

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [ ] All CI checks passing on main
- [ ] Release signed and published

---

## [v1.1.19] - 2026-05-14

### Summary

Release v1.1.19 -- critical Vault bug fix, merge conflict prevention, and House Keeping workflow hardening.

### Fixed

- [x] **Vault jq False Handling**: Fixed `vault_status()` in `scripts/vault/vault-commands.sh` to correctly parse `"sealed": false` from Vault health API. jq's `//` operator treats JSON `false` as falsy, causing all password/credential commands to silently exit with empty output. Changed query to use `has("sealed")` with explicit boolean stringification. (Fixes #1229)
- [x] **CHANGELOG Conflict Markers**: Removed git conflict markers (`<<<<<<< HEAD`, `=======`, `>>>>>>> origin/main`) accidentally committed during v1.1.18 dev->main promotion PR. (Fixes #1224)
- [x] **Stack Status Under-reporting**: Fixed `lib/aixcl/commands/stack.sh` to include missing Alertmanager and 6x Vault Agent sidecars in `stack status` output. Status now correctly reports all 19 services for the `sys` profile. (Fixes #1219)
- [x] **Body Pre-population Rule Accuracy**: Corrected AGENTS.md to state that `create-issue.sh` does not support `--body-file` and that raw `gh issue create --body-file` should be used for pre-populated issues. (Fixes #1217)

### Changed

- [x] **House Keeping Section**: Added Section 11 to AGENTS.md with release metadata standardization, RC naming conventions, body pre-population rules, merge conflict prevention, and "Do Not Close Issues That PRs Will Auto-Close" rule. (Fixes #1215, #1226, #1227, #1228)
- [x] **Release Template Standardization**: Updated `.github/RELEASE_TEMPLATE.md` to v3.0 with standard categories (Added, Changed, Fixed, Removed), removed redundant Installation block, and updated link paths. Release workflow now enforces `AIXCL vX.Y.Z` title format. (Fixes #1213)
- [x] **AGENTS.md Version**: Bumped from 1.5 to 1.6, last_updated to 2026-05-14. (Fixes #1215)

### Related Issues

- [x] Fixes #1213 - Remove redundant installation block from release template
- [x] Fixes #1215 - Add House Keeping section to AGENTS.md
- [x] Fixes #1217 - Correct Body Pre-population Rule in AGENTS.md
- [x] Fixes #1219 - Stack status under-reports services and restart has dependency conflicts
- [x] Fixes #1224 - Add merge conflict prevention to AGENTS.md
- [x] Fixes #1229 - vault_passwords and vault_credentials return empty output

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [ ] All CI checks passing on main
- [ ] Release signed and published

---

## [v1.1.18] - 2026-05-14

### Summary

Release v1.1.18 -- stack status reporting fix, AGENTS.md housekeeping, and release template standardization.

### Added

- [x] **House Keeping Section**: Added Section 11 to AGENTS.md with release metadata standardization, RC naming conventions, release template compliance checklist, and clean house verification. (Fixes #1215)
- [x] **Stack Status Services**: Expanded `stack status` to report all 19 services for `sys` profile, including Alertmanager and 6x Vault Agent sidecars. (Fixes #1219)

### Changed

- [x] **AGENTS.md Version**: Bumped from 1.5 to 1.6, last_updated to 2026-05-14. (Fixes #1215)

### Fixed

- [x] **Body Pre-population Rule**: Corrected AGENTS.md to accurately state that `create-issue.sh` does not support custom body files. Directs to `gh issue create --body-file` for pre-populated items. (Fixes #1217)
- [x] **Stack Status Under-reporting**: Fixed `lib/aixcl/commands/stack.sh` to include missing Alertmanager and vault agent checks. (Fixes #1219)

### Related Issues

- [x] Fixes #1215 - Add House Keeping section to AGENTS.md
- [x] Fixes #1217 - Correct Body Pre-population Rule in AGENTS.md
- [x] Fixes #1219 - Stack status under-reports services and restart has dependency conflicts

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [x] All CI checks passing on main
- [x] Release signed and published

---

## [v1.1.17] - 2026-05-13

### Summary

Release v1.1.17 -- pgAdmin version bump, release workflow fixes, and changelog policy documentation.

### Added

- [x] **Changelog Update-at-Release Policy**: Documented in `development-workflow.md` that CHANGELOG updates happen at release time, not merge time. The `[Unreleased]` section is a placeholder; individual PRs must not edit CHANGELOG.md. (Fixes #1208)

### Fixed

- [x] **Release Changelog Extraction**: Fixed release workflow `awk` regex to use `index()` literal matching for version headers, preventing bracket interpretation issues. (Fixes #1204)

### Changed

- [x] **pgAdmin Upgrade**: Bumped pgAdmin from 9.14.0 to 9.15.0 in `services/docker-compose.yml`. (Fixes #1206)

### Related Issues

- [x] Fixes #1204 - Fix release workflow changelog extraction
- [x] Fixes #1206 - Bump pgAdmin to 9.15.0
- [x] Fixes #1208 - Document CHANGELOG update at release time policy

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [x] All CI checks passing on main
- [x] Release signed and published

---

## [v1.1.16] - 2026-05-13

### Summary

Release v1.1.16 -- Open WebUI update, rootless Podman verification, and workflow documentation hardening.

### Added

- [x] **Rootless Podman Verification**: `./aixcl utils check-env` now automatically displays the Podman rootless status during environment checks, mirroring the manual verification step in README.md. (Fixes #1181)
- [x] **Emergency Workflow Override Protocol**: Documented explicit authorization mechanism for proceeding without a pre-existing issue. Requires human operator instruction, retroactive documentation, and `[OVERRIDE]` commit prefix. (Fixes #1193)
- [x] **Human in the Loop Policy**: Formalized that Agent fills `[x]` for agent-completed checklist items, while human fills `[x]` for manual verification items. The checklist serves as a gate, not passive decoration. (Fixes #1193)

### Changed

- [x] **Open WebUI Upgrade**: Bumped Open WebUI from v0.9.4 to v0.9.5 in `services/docker-compose.yml`. (Fixes #1185)
- [x] **Agent Terminology**: Replaced "AI" with "Agent" across all workflow documentation for clarity and precision. (Fixes #1193)
- [x] **Wrapper Scripts as Standard**: Elevated `create-issue.sh` and `create-pr.sh` from "recommended" to canonical usage in workflow documentation. (Fixes #1193)

### Fixed

- [x] **Dead Code Removal**: Removed the unused `PROFILE_SERVICES` associative array from `lib/cli/profile.sh`. (Fixes #1179)

### Removed

- [x] **`.ai-context/` from `.gitignore`**: Removed exclusion for `.ai-context/` directory. All agent work goes to `/tmp` to prevent repository noise. (Fixes #1193)

### Related Issues

- [x] Fixes #1179 - Remove dead PROFILE_SERVICES associative array
- [x] Fixes #1181 - Add rootless Podman verification to check-env
- [x] Fixes #1185 - Bump Open WebUI to v0.9.5
- [x] Fixes #1189 - Update README for automatic rootless verification
- [x] Fixes #1193 - Update workflow documentation for Human in the Loop model

### Verification

- [x] CHANGELOG updated
- [x] All CI checks passing on dev
- [x] All CI checks passing on main
- [x] Documentation updated
- [x] Workflow templates updated

---

## [v1.1.15] - 2026-05-12

### Summary

Vault init hardening, Vault health check fix, and CI action updates.

### Fixed

- [x] **Vault Init Hardening**: The Vault initialization script creates the database engine roles, policies and AppRole authentication reliably; stack start refreshes the agents with the Vault token. (Fixes #1170)
- [x] **Vault Health Check**: The Vault container health check uses `CMD-SHELL`; the array form silently failed inside the container. (Fixes #1167)

### Changed

- [x] **CI Actions**: Bumped `actions/checkout` from 4 to 6 and `actions/dependency-review-action` from 4 to 5. (#1175, #1174)

---

## [v1.1.14] - 2026-05-11

### Summary

Vault status jq fix, vLLM entrypoint hardening, and security documentation.

### Fixed

- **vault_status jq false/unreachable bug**: `vault_status` used `.sealed // "unreachable"` which always evaluated to `"unreachable"` when Vault was unsealed (jq treats `false` as falsy in the `//` alternative operator). This silently caused `vault passwords` and `vault credentials` to exit without output. Fixed by replacing `//` with `if has("sealed") then (.sealed | tostring) else "unreachable" end`. (Fixes #1159)

### Related Issues

- [x] Fixes #1159 - vault_status jq treats false as unreachable

---

## [v1.1.13] - 2026-05-11

### Summary

Vault production mode, dynamic credential revocation hardening, and operational stability fixes.

### Security

- [x] **Vault Production Mode**: Migrated Vault from ephemeral dev mode to production file-storage backend with persistent secrets across restarts. Unseal keys (5-of-5, threshold 3) and root token are GPG-encrypted and stored in `.security/` (gitignored). Stack start auto-unseals using the operator's GPG key. (Fixes #1159)
- **Dynamic Credential Revocation Hardening**: Vault database roles now include `revocation_statements` (`REASSIGN OWNED BY`, `DROP OWNED BY`, `DROP ROLE`) preventing SQLSTATE 2BP01 shutdown loops when dynamic roles own PostgreSQL objects. (Fixes #1159)
- **Postgres Connection Config Sync**: Vault database engine always re-POSTs the current PostgreSQL password on init, preventing authentication failures after password changes. Previously skipped if config already existed. (Fixes #1159)

### Fixed

- **Bootstrap Agent Cascade Seal**: Bootstrap agent refresh no longer seals Vault via `depends_on` restart cascade -- `--no-deps` flag added to agent recreate. (Fixes #1159)
- **Shell Script Execute Bits**: Restored execute permissions on `vault-init.sh`, `completion/aixcl.bash`, and all runtime shell scripts stripped by editor tooling. (Fixes #1159)

### Changed

- **Bash Autocomplete**: Added missing vault subcommands (`start`, `stop`, `restart`, `unseal`, `logs`) to `completion/aixcl.bash`. (Fixes #1159)
- **Agent Configuration Template**: The local agent configuration file is gitignored and a vanilla template ships instead, so personal settings are never committed. (Fixes #1154)

### Related Issues

- [x] Fixes #1159 - Vault production mode

---

## [v1.1.12] - 2026-05-10

### Summary

Codebase audit: dead script removal, shell bug fixes, and duplicate logic elimination.

### Removed

- **Dead Script Cleanup**: Deleted `scripts/setup-rootless-env.sh` (duplicate of `setup-podman-rootless.sh` with bugs), `scripts/runtime/openwebui-v2.sh` (unreferenced), and `scripts/runtime/openwebui.sh` (mounted but never executed). Removed dead volume mount from `docker-compose.yml`. Rewrote `scripts/README.md` to reflect actual directory structure. (Fixes #1144)

### Fixed

- **Shell Script Bugs**: Removed macOS `sed -i ''` dead code from `stack.sh`; fixed profile display bug in `get_profile_services`; corrected startup message; added missing services to `ALL_SERVICES` in `common.sh` (`vault-agent-postgres`, `vault-agent-openwebui`, `vault-agent-grafana-bootstrap`, `alertmanager`); removed leading whitespace from function definitions; removed premature `COMPOSE_CMD` initialisation before `set_compose_cmd()` runs; removed deprecated `config` command from bash completion. (Fixes #1145)

### Changed

- **Duplicate Logic Elimination**: Extracted triplicated stopped-status output block in `stack.sh` into `_print_stopped_status()` helper. Extracted duplicated `agent config` model-clearing block in `engine.sh` into `_clear_agent_model()` helper. (Fixes #1146)

### Related Issues

- Fixes #1144 - Dead script removal
- Fixes #1145 - Shell script bugs
- Fixes #1146 - Duplicate logic elimination

---

## [v1.1.11] - 2026-05-10

### Summary

CI hardening, vault image fix, prune reliability improvements, and developer experience polish.

### Added

- **check-ascii-markdown CI Job**: New CI job blocks non-ASCII Unicode punctuation (em dashes, smart quotes, non-breaking spaces) in markdown files. Replaced all such characters with ASCII equivalents across 16 files. (Fixes #1127)

### Fixed

- **CI Workflow Hardening**: Replaced non-existent `actions/checkout@v6` with `@v4` across all 7 workflow files; added `.yamllint.yml` config making YAML validation blocking; removed duplicate `check-env` and `check-line-endings` jobs from `integration-tests.yml`; fixed `./aixcl --help` to `./aixcl help` in `quick-tests.yml`. (Fixes #1143)
- **Vault Image Short-Name Resolution**: Qualified all Vault image references with `docker.io/hashicorp/vault:1.18` to fix pull failure after `prune --all`. (Fixes #1140)
- **prune --all Reliability**: Added `stack stop` before force-removing containers in `prune --all` to prevent orphaned volumes. Added `PURGE` confirmation prompt with clear summary of destructive actions. Fixed bash completion script path after `prune --all` restores pre-install state. (Fixes #1133, #1130)

### Changed

- **Quick Start Reordering**: Moved bash completion install into Quick Start Step 2 alongside shell reload and renumbered subsequent steps. (Fixes #1136)
- **README**: Removed agent CLI testing instructions.

### Related Issues

- Fixes #1127 - check-ascii-markdown CI job
- Fixes #1130 - prune --all state restoration
- Fixes #1133 - prune --all orphaned volumes
- Fixes #1136 - bash completion Quick Start placement
- Fixes #1140 - vault image short-name resolution
- Fixes #1143 - CI workflow audit

---

## [v1.1.10] - 2026-05-09

### Summary

NVIDIA CDI auto-configured on stack start -- no manual setup step required.

### Added

- **NVIDIA CDI Auto-Configuration on Stack Start**: `stack start` now automatically generates the NVIDIA CDI spec if NVIDIA hardware and `nvidia-ctk` are present but no CDI devices are registered. Tries `/etc/cdi/nvidia.yaml` (system-level) first, falls back to `~/.config/cdi/nvidia.yaml`. Non-fatal -- stack start continues with a warning if generation fails. (Fixes #1123)

### Related Issues

- Fixes #1123 - Auto-configure NVIDIA CDI on stack start

## [v1.1.9] - 2026-05-09

### Summary

GPU support restored for Podman and Grafana dashboard provisioning fixed.

### Fixed

- **GPU Support Restored for Podman**: Restored full GPU support broken by the Docker-to-Podman migration. Root causes: podman-compose silently ignores `deploy.resources.reservations.devices` (Docker Swarm syntax); NVIDIA CDI was never configured; wrong exporter image (DCGM incompatible with WSL2). (Fixes #1118)
- **NVIDIA CDI Auto-Configuration**: Added `setup_nvidia_cdi()` to `setup-podman-rootless.sh` to generate the NVIDIA CDI spec (`/etc/cdi/nvidia.yaml`) required for Podman GPU device allocation. CDI status now verified by `--verify` flag. (Fixes #1118)
- **Podman GPU Compose Overlay**: Added `docker-compose.gpu-podman.yml` with CDI device entries for all GPU services. Restructured `set_compose_cmd()` to detect the container runtime before applying GPU overlays, loading the correct overlay per runtime. (Fixes #1118)
- **GPU Metrics Exporter Replaced**: Replaced DCGM exporter (requires NVML, incompatible with WSL2) with `utkuozdemir/nvidia_gpu_exporter` (nvidia-smi based, WSL2 compatible) on port 9445. (Fixes #1118)
- **Grafana GPU Dashboard Corrected**: Fixed `gpu-metrics.json` utilization expression (`nvidia_smi_utilization_gpu_ratio * 100`) and aligned all panel queries to exporter metric names. (Fixes #1118)
- **Stack Status Health Check Port**: Updated `stack.sh` GPU exporter health check from port 9400 (DCGM) to 9445. (Fixes #1118)
- **Grafana Duplicate Dashboard Folder**: Fixed provisioning mismatch that created an empty `AIXCL` folder and a populated `AIXCL Dashboards` folder. Dashboard provider now matches the folder name used by alert rules. (Fixes #1116)

### Related Issues

- Fixes #1116 - Grafana dashboard provisioning creates duplicate folders
- Fixes #1118 - GPU not available to Podman after Docker migration CDI not configured

## [v1.1.8] - 2026-05-09

### Summary

Profile cleanup, reliability fixes, and stack startup UX improvements.

### Changed

- [x] **Profiles**: Removed the deprecated `usr`, `dev` and `ops` profiles from the CLI, CI, scripts and docs; only `bld` and `sys` are valid. (#1085, #1087)
- [x] **Test Suite Profile**: Tests run against the `sys` profile only, for maximum coverage. (#1103)
- [x] **Prune**: Renamed `utils clean` to `utils prune` and added `utils prune --all` for a full wipe including images, with bash completion. (#1091, #1099)
- [x] **Startup Health Wait**: `stack start` waits for every service to pass its health check before printing the final status, and reports progress during database initialisation. (#1108)
- [x] **Setup Alias**: Documented the `aixcl-setup` bash alias in the README. (#1091)

### Fixed

- [x] **Vault Bootstrap Deadlock**: `stack start` no longer deadlocks waiting for KV data that Vault itself must write. (#1095)
- [x] **postgres-exporter Startup**: Removed a duplicate bash shebang and restored the execute permission on the entrypoint. (#1101)
- [x] **PR Validation Race**: Assignee and label checks read the live GitHub API instead of the webhook payload. (#1093)
- [x] **Grafana Provisioning Warnings**: Explicit folder name and plugins directory. (#1089)
- [x] **Prune Completion and Engine**: Bash completion offers `prune`, and `utils prune` uses the active engine, so volumes are removed. (#1097, #1106)

---

## [v1.1.7] - 2026-05-07

### Summary

Security hardening, infrastructure reliability, and governance improvements.

### Security

- **Eliminated Baked-In Credential Defaults**: Removed all hardcoded password fallbacks from Docker Compose and service entrypoints. Services now fail fast if Vault secrets are missing. (Fixes #1076)
- **Restart-Safe Password Preservation**: Grafana and pgAdmin entrypoints now detect first-start vs restart, preserving user-changed passwords across container restarts. (Fixes #1079)
- **Vault Single-Source-of-Truth**: Unified credential sync across all services with Vault KV storage as the sole password authority. (Fixes #1051, #1052)
- **Vault Bootstrap Race Condition Fixed**: Replaced static 5s sleep with active Vault KV polling loop (up to 30s), preventing services from starting with empty password files. (Fixes #1055)

### Infrastructure

- **Auto-Run Vault Init**: `stack start` now automatically triggers `vault init` to prevent bootstrap race conditions. (Fixes #1054)
- **Grafana Entrypoint Permissions**: Restored correct file permissions and corrected CLI log message in Grafana entrypoint. (Fixes #1053)

### Governance and Workflow

- **PR Creation Governance**: Tightened workflow to prevent label-assignee race conditions. (Fixes #1068)
- **PR Validation Reliability**: Fixed silent failures in PR validation workflow by adding proper GitHub CLI authentication and error visibility. (Fixes #1073, #1080)
- [x] **GPG Terminal Setup**: Documented terminal configuration requirements and added `configure_terminal` helper to `setup-gpg.sh`. (Fixes #1071)
- **Security Documentation**: Created missing security documentation referenced by SECURITY.md. (Fixes #1064)

### Configuration

- **Cloud Provider Agnostic**: Made `agent config` provider-agnostic and removed hardcoded `small_model` to enable cloud provider fallback. (Fixes #1058, #1062)
- **Environment Variable Hardening**: Replaced hardcoded Vault dev token and PostgreSQL fallback with proper environment variable configuration. (Fixes #998)

### Documentation

- **Agent Context Update**: Updated `agent-context.md` with latest conventions and references. (Fixes #1057)

### Related Issues

- Fixes #998 - Replace hardcoded Vault dev token
- Fixes #1051 - Vault single-source-of-truth credential sync
- Fixes #1053 - Grafana entrypoint permissions
- Fixes #1054 - Auto-run vault init after stack start
- Fixes #1055 - Poll Vault KV for bootstrap passwords
- Fixes #1057 - Update agent-context.md
- Fixes #1058 - Remove hardcoded small_model
- Fixes #1062 - Make agent config provider-agnostic
- Fixes #1064 - Create missing security documentation
- Fixes #1068 - Tighten PR creation governance
- Fixes #1071 - Document GPG terminal setup
- Fixes #1073 - Fix PR validation race condition
- Fixes #1076 - Remove baked-in credential defaults
- Fixes #1079 - Respect user-changed passwords after first start
- Fixes #1080 - PR validation workflow authentication

---

## [v1.1.6] - 2026-05-05

### Summary

Agent configuration alignment and README improvements.

### Configuration

- **Agent Config Schema Alignment**: Enhanced agent config with official schema features including shell, logLevel, snapshot, share, autoupdate, username, and watcher ignore patterns (Fixes #1041)
- **Small Model Support**: Added small_model configuration for fast lightweight tasks like title generation
- **Artifact Prevention**: Updated .gitignore to prevent accidental commits of npm artifacts (node_modules, package-lock.json, bun.lock)

### Documentation

- **README Access Points**: Added missing observability services to Access Points table (Loki port 3100, Alertmanager port 9093) and simplified Vault credentials notes (Fixes #1030)

### Related Issues

- Fixes #1041 - Release v1.1.6
- Fixes #1030 - Refresh README service list and access points

---

## [v1.1.5] - 2026-05-05

### Summary

Governance consolidation and documentation overhaul.

### Governance

- **Consolidated agent governance**: Eliminated `ai/` directory duplication by moving all agent definitions, skills, and rules into `.agent-mirror/` per the canonical agent layout (Fixes #1033)
- **Removed stale references**: Cleaned up `ai/` and `.agent-mirror/commands/` references from `AGENTS.md`, `agent config`, and documentation (Fixes #1035)

### Documentation

- **Documentation overhaul**: Restructured `docs/` for clarity, aligned `agent config` with `.agent-mirror/` conventions, and added `.agent-mirror/rules/` for workflow, formatting, and security constraints (Fixes #1031)

### Related Issues

- Fixes #1031 - Docs overhaul and agent config alignment
- Fixes #1033 - Consolidate agent governance and eliminate ai/ duplication
- Fixes #1035 - Remove stale ai/ and .agent-mirror/commands/ references

---

## [v1.1.4] - 2026-05-05

### Summary

Vault credential hardening and tooling fixes.

### Security

- **Eliminated PostgreSQL Password Fallback**: Removed `POSTGRES_PASSWORD` and `POSTGRES_PASSWORD_FILE` from postgres service in `docker-compose.yml`. Entrypoint now polls Vault bootstrap agent and fails hard if secret unavailable (Fixes #1019)
- **Postgres Exporter Vault Hardening**: Fixed binary path and removed password leak from compose (Fixes #1017, #1025)
- **Vault Credential Isolation**: Eliminated `POSTGRES_PASSWORD` fallback in `docker-compose.yml`. Passwords now exclusively from `/run/secrets/postgres-password` (Fixes #1010)
- **Entrypoint Environment Hardening**: Open WebUI and pgAdmin entrypoints now preserve Vault credentials across `su` user switches (Fixes #1012)

### Fixed

- **Bash Completion Drift**: Added missing `restart`, `config`, `init`, and `export-quadlet` commands (Fixes #1021)
- **Postgres Exporter Startup**: Corrected binary path from `/postgres_exporter` to `/bin/postgres_exporter` (Fixes #1025)
- **Clean Build Silent Failure**: `stack start` silently exited with code 1 on fresh installations because `.env.example` was missing `PROFILE=` and `grep | sed` pipelines failed under `set -e` (Fixes #1008)
- **PostgreSQL Password Sync**: Entrypoint script syncs admin password from Vault on restart using temporary `pg_ctl` start (Fixes #993)
- **Service Credential Leaks**: Vault manages all service passwords. This release removes last traces of password fallbacks from compose and entrypoints (Fixes #1010)

### Documentation

- **README Quick Start**: Added `./aixcl stack init` step and `utils bash-completion` / `utils prune` commands (Fixes #1020)

### Infrastructure

- **Grafana Vault Entrypoint**: `grafana-entrypoint.sh` reads admin password from `/run/secrets/grafana-password` (Fixes #1005)
- **Vault Bootstrap Agents**: Agent sidecars for Open WebUI, pgAdmin, Grafana, and PostgreSQL fetch static passwords from Vault KV (Fixes #998)

### Related Issues

- Fixes #1019 - Remove hardcoded postgres password from docker-compose.yml
- Fixes #1020 - Update README with missing init step and utils commands
- Fixes #1021 - Fix bash completion script drift
- Fixes #1025 - Fix postgres-exporter binary path in vault entrypoint

---

## [v1.1.2] - 2026-05-03

### Summary

Shared container lifecycle utilities, issue creation safety, and CI race condition fix.

### Added

- **Shared Container Lifecycle Utilities**: New `lib/core/service_utils.sh` module with `container_start()`, `container_stop()`, `container_restart()` (#968)
- **Vault Lifecycle Commands**: `./aixcl vault start|stop|restart` now available, using same code path as `stack service` (#968)

### Refactored

- **Stack Service Delegation**: `start_service()` and `stop_service()` in `lib/aixcl/commands/stack.sh` now delegate to shared `service_utils.sh` (#968)

### Documentation

- **Issue Creation Safety**: Templates updated with `--body-file` warnings; DEVELOPMENT.md shows safe `--body-file` patterns; `workflow-guard` skill validates issue body cleanliness (#970)
- **PR Validation Race Condition**: DEVELOPMENT.md updated to always pass `--assignee` to `gh pr create` and warn about the race condition (#972)

## [v1.1.1] - 2026-05-03

### Summary

Simplification release -- Vault is now optional in `usr` and `dev` profiles. Documentation cleaned up per lean repository policy.

### Changed

- **Profile-Gated Vault**: Vault and bootstrap containers are no longer started in `usr` and `dev` profiles (#960)
  - `usr`: ollama, postgres only (2 services)
  - `dev`: ollama, open-webui, postgres, pgadmin only (4 services)
  - `ops` and `sys`: still include full Vault stack
- **Vault CLI Commands**: `./aixcl vault <cmd>` now shows "Vault not enabled" message when profile lacks Vault

### Fixed

- **Grafana Comment**: Removed stale Alloy reference from log-alerts.yml (#962)

### Documentation

- **Docs Audit**: Deleted 17 stale, dated, or generated files (#961)
  - Removed: reports, test plans, compliance analyses, agent templates, monitoring assessments
  - Removed all Alloy references from remaining docs
  - No Alloy mentions remain in docs/ directory

## [v1.1.0] - 2026-05-03

### Summary

Release v1.1.0 - Vault integration hardening and observability cleanup. This release includes 9 commits focusing on Vault secrets volume mounting, Alpine container compatibility, and removal of deprecated Alloy service.

### Added

- **Vault Secrets Volume Mounting**: Mount Vault secrets volume into open-webui and pgadmin containers (#953)
  - Open WebUI and pgAdmin now read credentials from /run/secrets/ via aixcl-vault-secrets volume
  - Entrypoint scripts persist passwords to /var/lib/pgadmin for non-root user (UID 5050)
- **Vault CLI Logs Subcommand**: Add ./aixcl vault logs [n] for viewing Vault init/bootstrap output (#949)

### Fixed

- **POSIX/Alpine Compatibility**: Change vault bootstrap scripts from bash to sh (#950, #951)
  - Alpine-based hashicorp/vault:1.18 image does not include bash
  - Changed shebang from bash to sh, removed unsupported local variables
- **Bootstrap Container Permissions**: Add DAC_OVERRIDE capability (#952)
  - Allows bootstrap containers to write to aixcl-vault-secrets volume (owned by UID 999)

### Changed

- **Remove Deprecated Alloy Service**: Clean up alloy from docker-compose.yml (#955, #956)
  - Removed alloy service definition (~38 lines) and aixcl-alloy-data volume
  - Eliminates noisyy errors on stack stop/restart for non-existent container
- **PR Workflow Policy**: Established the strict PR workflow policy and a PR validation workflow enforcing the formatting standards.

### Deprecated

- Alloy service removed entirely. Use Loki+Promtail for log aggregation instead.

## [v1.0.0] - 2026-04-30

### Summary

**Official v1.0.0 Release** - Production-ready AIXCL platform. This release finalizes 9 release candidates with comprehensive infrastructure improvements, devcontainer fixes, and repository governance. Key achievements include complete Codespaces compatibility, proper CODEOWNERS configuration, and robust branch protection.

### Added

- **Devcontainer Simplification**: Consolidated lifecycle scripts and fixed Codespaces compatibility (#888)
  - Merged 4 scripts into 1 post-attach script with first-run detection
  - Removed external volume requirement for automatic Codespaces provisioning
  - Renamed devcontainer to 'codespace devcontainer' for clarity
  - Fixed docker-compose paths for correct file resolution

### Changed

- **CODEOWNERS Configuration**: Updated to reflect sole maintainer ownership (#893)
  - Set @sbadakhc as default owner for entire repository
  - Simplified from 10-line multi-owner to 3-line single-owner configuration
  - Added documentation comment explaining ownership model

### Infrastructure

- **Branch Protection**: Configured active rulesets for main and dev branches
  - Main: Requires 1 review + CODEOWNERS approval
  - Dev: Requires PR with CODEOWNERS approval (0 reviews for flexibility)
  - Code scanning and quality checks enforced on both branches

- **CI/CD Improvements**: Split tests into quick and integration workflows
  - Updated docker/setup-buildx-action to v4 for Node.js 24 compatibility
  - All CI checks passing consistently

### Contributors

Special thanks to all contributors across 9 release candidates who helped achieve this production-ready release.

---

## [v1.0.0-rc9] - 2026-04-30

### Summary

Release Candidate 9 for v1.0.0. This release includes 25+ commits since RC8 with major improvements to engine stability, volume management, and CI/CD infrastructure. Key highlights include GPU startup fixes for llama.cpp, standardized volume naming across contexts, and comprehensive CI tests for all three inference engines.

### Added

- **CI/CD Testing**: Comprehensive devcontainer engine tests for all three engines (Ollama, llama.cpp, vLLM) (#882)
  - Automated testing in CPU-only mode for GitHub Actions
  - Volume persistence validation
  - Engine switching tests
  - Volume consistency validation script

### Fixed

- **llama.cpp GPU Support**: Fixed container startup error by properly configuring volumes and entrypoint in GPU compose (#884)
  - Removed broken shell entrypoint override
  - Added proper volume mounts for models and entrypoint script
  - Container now starts successfully with GPU support

### Changed

- **Volume Management**: Standardized volume naming across local Docker, devcontainer, and GitHub Codespaces (#883)
  - Renamed all volumes to use `aixcl-*` prefix (e.g., `aixcl-ollama-data`, `aixcl-llamacpp-data`)
  - Volumes now marked as `external: true` for persistence across contexts
  - Added `init-volumes.sh` script for one-time volume initialization
  - Stack start automatically checks and initializes volumes

### Infrastructure

- **llama.cpp Model Format**: Fixed default INFERENCE_MODEL to use full HuggingFace path format (#879)
  - Changed from filename-only to full path: `Qwen/Qwen2.5-Coder-0.5B-Instruct-GGUF/qwen2.5-coder-0.5b-instruct-q4_k_m.gguf`
  - Aligns with README documentation
  - Fixes model download issues in devcontainer workflows

### Contributors

Thanks to all contributors who helped improve engine stability, volume management, and testing infrastructure.

---

## [v1.0.0-rc8] - 2026-04-22

### Summary

Release Candidate 8 for v1.0.0. This release includes 12 commits since RC7 with focus on documentation accuracy and transparency. Major improvements include correcting Podman support claims, fixing documentation inconsistencies, and enhancing README completeness.

### Documentation

- **Podman Support**: Corrected claims to reflect experimental status (#864)
- **README**: Added missing CLI commands to Quick Start table (#862)
- **Documentation**: Fixed orphaned links, outdated paths, and formatting issues (#857-#861)

### Contributors

Thanks to all contributors who helped improve documentation clarity and accuracy.

## [v1.0.0-rc7] - 2026-04-22

### Summary

Release Candidate 7 for v1.0.0. This release includes 35 commits since RC6 with significant additions including the new `/release` automation command, improved slash command infrastructure with context-aware execution, Alertmanager service integration, Open WebUI upgrade to v0.9.1, and enhanced Grafana dashboards.

### Added

- **Release Automation**: New `/release` slash command to automate the complete release process from version detection to GitHub Release publication (#845)
- **Release Templates**: Standardized release note templates in `ai/templates/release/` and `.github/RELEASE_TEMPLATE.md` (#843)
- **Alertmanager Service**: Integrated Alertmanager for observability stack alerting (#822)
- **Platform Commands**: New slash commands for comprehensive platform health reporting:
  - `/platform` - Live platform health report with models, ports, volumes, firing alerts
  - `/status` - Quick triage command for inference, postgres, webui, docker
  - `/report` - Workflow progress reporting
- **Context-Aware Execution**: Enhanced `/workflow`, `/commit`, `/pr`, `/branch` commands with automatic state detection

### Changed

- **Open WebUI Upgrade**: Updated from v0.8.12 to v0.9.1 incorporating latest security fixes and features (#839)
- **Grafana Dashboard**: Updated docker-containers dashboard to include all 13 services including vllm, alertmanager, nvidia-gpu-exporter, alloy, loki, cadvisor, node-exporter, postgres-exporter (#841)

### Fixed

- Security hardening compatibility fixes for vLLM entrypoint (#836)
- Removed security hardening from pgAdmin due to su authentication failure (#837)
- Added security hardening to postgres container (#835)
- Added security hardening to nvidia-gpu-exporter container (#825)

### Documentation

- Service addition checklist and references documentation
- AGENTS.md v1.5 alignment and output formatting guidance
- Comprehensive security hardening documentation

### Related Issues

- Fixes #844 - Release automation command
- Fixes #842 - Release note templates
- Fixes #840 - Grafana dashboard updates
- Fixes #838 - Open WebUI upgrade
- Fixes #836 - vLLM security hardening compatibility
- Fixes #837 - pgAdmin security reversion
- Fixes #835 - PostgreSQL container security
- Fixes #825 - nvidia-gpu-exporter security
- Fixes #822 - Alertmanager service
- Part of #802 - Context-aware slash commands

---

## [v1.0.0-rc6] - 2026-04-20

### Summary

Release Candidate 6 for v1.0.0. This release includes 15+ commits since RC5 focusing on container security hardening with Linux capability restrictions and defense-in-depth controls for all observability services.

### Security

- **Container Capability Restrictions**: Implemented comprehensive security hardening for 6 observability services (prometheus, grafana, loki, postgres-exporter, node-exporter, alloy) with the following controls:
  - `cap_drop: ALL` - Remove all Linux capabilities
  - `security_opt: no-new-privileges:true` - Prevent privilege escalation
  - `read_only: true` - Read-only root filesystem (where applicable)
  - `tmpfs` mounts - Writable temporary space with noexec,nosuid
  - `:ro` bind mounts - Read-only configuration mounts
  
- **Service Security Matrix**: Each hardened service now runs with minimal privileges:
  | Service | User | cap_drop | no-new-priv | read_only |
  |---------|------|----------|-------------|-----------|
  | prometheus | default | ALL | [x] | [x] |
  | grafana | default | ALL | [x] | [ ]* |
  | loki | default | ALL | [x] | [ ]* |
  | postgres-exporter | 65534:65534 | ALL | [x] | [x] |
  | node-exporter | 65534:65534 | ALL | [x] | [x] |
  | alloy | 12345:12345 | ALL | [x] | [x] |
  
  *\*Requires data volume writes*

- **Security Documentation**: Added comprehensive Section 6 to `docs/operations/security.md` covering:
  - Container security hardening overview
  - Service security matrix with all 9 services
  - Verification commands for container inspection
  - Troubleshooting guide for restricted containers

### Added

- Capability restrictions Phase 1: prometheus, grafana, loki, postgres-exporter (#784, #785)
- Capability restrictions Phase 2: node-exporter, alloy (#786, #787)
- Security options Phase 3: no-new-privileges, read_only, tmpfs mounts (#788, #789)
- Documentation Phase 4: Complete security hardening documentation (#790, #791)
- AGENTS.md output formatting guidance for consistent tabular reports (#782, #783)

### Related Issues

- Fixes #705 - Container Capability Restrictions Implementation (all 4 phases complete)
- Part of #698 - Container Security Hardening Initiative

---

## [v1.0.0-rc5] - 2026-04-20

### Summary

Release Candidate 5 for v1.0.0. This release includes 27 commits since RC4 with critical bug fixes, llamacpp model pre-flight checks, and continued non-root container migrations.

### Added

- **Llamacpp Pre-flight Check**: Added validation to prevent stack start when no llamacpp model is configured (#775)

### Changed

- Preserved DATABASE_URL environment variable when Open WebUI switches to non-root user (#773)
- Moved PostgreSQL wait logic to entrypoint script for better startup handling (#771)
- Pre-created logs directory to prevent root ownership issues (#770)
- Added PostgreSQL readiness check to Open WebUI startup sequence (#768)
- Ensured CLI profile flag updates .env on fresh installations (#766)

### Fixed

- Added network_mode and fixed permissions for pgAdmin container (#764)
- Fixed pgAdmin servers.json import permission issues (#759)
- Fixed docker-compose.yml corruption from models add command (#744)
- Fixed three critical issues: model selection, pgadmin connection, agent token limit (#740)
- Fixed pgAdmin permission errors with entrypoint script (#737)
- Removed database deletion from engine switch command (#736)
- Fixed environment variable consistency issues (#733)
- Fixed vLLM command syntax in docker-compose.yml (#732)
- Fixed llamacpp model name handling for full HF path API calls (#729)
- Fixed Ollama volume permissions with entrypoint script (#728)
- Fixed Open WebUI configuration for non-Ollama engines (#723)
- Fixed llama.cpp model configuration synchronization (#720)

### Security

- Run Open WebUI as non-root user (#721)
- Run vLLM as non-root user via entrypoint script
- Run llama.cpp as non-root user
- Run nvidia-gpu-exporter as non-root user
- Run node-exporter as non-root user (#718)
- Run Ollama as non-root user (#717)
- Hardened Alloy container security configuration with read_only and tmpfs (#716, #715)
- Run postgres-exporter as non-root user (#714)
- Run pgAdmin container as non-root user (#703)
- Run Loki container as non-root user (#702)
- Run Grafana container as non-root user (#701)
- Run Prometheus container as non-root user (#700)
- Run PostgreSQL container as non-root user (#699)

---

## [v1.0.0-rc4] - 2026-04-20

### Summary

Release Candidate 4 for v1.0.0. This release includes critical bug fixes for Open WebUI PostgreSQL support, pgAdmin integration, and engine management.

### Added

- PostgreSQL readiness check to Open WebUI entrypoint
- Pre-create logs directory with correct ownership
- Environment configuration documentation

### Changed

- Improved pgAdmin servers.json import handling
- Enhanced CLI profile flag behavior on fresh install
- Updated default vLLM model from 7B to 0.5B

### Fixed

- Fixed pgAdmin connection and permission issues
- Fixed Open WebUI SQLite fallback when PostgreSQL unavailable
- Fixed root-owned logs directory creation
- Fixed CLI profile persistence
- Fixed docker-compose.yml corruption from models add
- Fixed vLLM command syntax
- Fixed llamacpp model validation

### Documentation

- Added Open WebUI Direct Connections documentation for vLLM/llama.cpp setup
- Updated environment configuration guide

---

## [v1.0.0-rc3] - 2026-04-10

### Summary

Release Candidate 3 for v1.0.0. This release includes 35+ commits since RC2 focusing on rootless/Podman support, multi-registry model pulls, vLLM stability fixes, and infrastructure improvements.

### Added

- **Rootless & Podman Support**: Code support for running AIXCL in rootless environments with both Docker and Podman. Docker rootless is verified; Podman support is implemented but experimental. Includes automated socket detection and permission handling for volumes (Fixes #498).
- **Native Multi-Registry Pulls**: Support for `hf.co/` and `huggingface.co/` URIs in the `models add` command, enabling direct pulls from Hugging Face for all supported engines (Fixes #497).
- **Podman Quadlet Generation**: New `stack export-quadlet` command to generate native Systemd unit files for robust, headless deployments. Note: Quadlet generation is functional but not fully tested with Podman (Fixes #499).
- **Integrated Model Inference Testing**: Merged prompt/response verification into the main `platform-tests.sh` suite for end-to-end reliability.

### Changed

- Renamed service/container from `openwebui` to `webui` across codebase and documentation (Fixes #433). Directory `webui/` and volume path `webui-data/`; display name "Open WebUI". Service contract file `webui.md` renamed to `webui.md`; script `build_and_push_openwebui.sh` renamed to `build_and_push_webui.sh`.
- Updated Open WebUI to v0.8.0 (Fixes #454)
- Updated Grafana to 12.4.2 (latest stable) (Fixes #680)
- Updated various service container images to latest versions (Fixes #677)

### Fixed

- **vLLM Token Limit Error**: Fixed vLLM compatibility issues with the peer agent using `--enforce-eager` flag to disable CUDA graph capture (Fixes #685, #682, #682)
- **ShellCheck SC2168**: Resolved ShellCheck errors in test infrastructure (Fixes #678)
- **Profile Services**: Fixed PROFILE_SERVICES to use current INFERENCE_ENGINE from .env (Fixes #675)
- **Grafana Version**: Corrected Grafana image tag to use valid stable version

### Infrastructure

- Added HuggingFace cache volume to vLLM service
- Improved vLLM test error handling for long startup times
- Enhanced workflow documentation with plain text formatting guidelines
- Added assignee requirements to issue and PR templates

### Documentation

- Updated workflow report format with consistent markdown tables (Fixes #688)
- Added documentation for test suite fixes (Fixes #670)

---

## [v1.0.0-rc2] - 2026-02-07

### Summary

Release Candidate 2 for v1.0.0. This release includes 58 commits since RC1 covering refactoring, bug fixes, feature enhancements, dependency updates, and documentation improvements.

### Added

- Token usage reporting with actual Ollama counts for accurate model usage tracking
- Agent orchestrator YAML configuration replacing legacy agent config
- Commercial licensing documentation (`COMMERCIAL.md`)
- Explicit timeouts to platform test script API calls
- orchestrator members test timeout increase to prevent false failures

### Changed

- Consolidated duplicated code between `aixcl` CLI and lib modules
- Replaced DEBUG print statements with proper logging throughout codebase
- Removed hardcoded confidence penalty heuristics from orchestrator
- Aligned primary model confidence wording and stage 2 ranking criteria
- Defaulted orchestrator to plain text responses
- Updated Open WebUI to v0.7.2
- Bumped `wheel` dependency from 0.45.1 to 0.46.2
- Updated README with privacy emphasis and profile testing options
- Improved documentation consistency across project

### Fixed

- Guarded interactive prompts against `set -e` on EOF
- Removed duplicate database save in non-streaming chat completions path
- Aligned platform test profile messaging
- Updated command references in help messages and error output
- Removed temporary `pr-body-temp.md` file

### Documentation

- Clarified IDE plugin omission from `RUNTIME_CORE_SERVICES`
- Added assignee and PR labeling requirements to development workflow
- Improved overall documentation consistency

---

## [v1.0.0-rc1] - 2025-12-26

### Summary

First release with user profiles, prompt persistence, and LLM Council.

### Added

#### Governance Model and Architecture Documentation
- **Governance Framework**: Added comprehensive architectural governance model in `docs/architecture/governance/`
  - Runtime Core vs Operational Services separation
  - Service contracts defining dependencies and boundaries
  - Profile definitions (core, dev, ops, full)
  - AI guidance for preserving architectural invariants
  - Stack status specification
- **Documentation Updates**: Updated README.md, docs, and manpage to reflect governance model
- **Bash Completion**: Updated completion script to reflect service categorization

#### Database Persistence for orchestrator
- **PostgreSQL Integration**: Added automatic PostgreSQL-based storage for orchestrator conversations
  - Automatic schema creation on startup via `ensure_schema()` function
  - Migration system with `001_create_chat_table.sql` for initial schema setup
  - Support for both Open WebUI and IDE plugin conversations via `source` field
  - Conversation tracking with unique IDs generated from message hashes
  - Full message history preservation with stage data (Stage 1, 2, 3 responses)

- **Database Storage Module** (`orchestrator/backend/db_storage.py`):
  - `create_agent_conversation()` - Create new agent conversations
  - `get_agent_conversation()` - Retrieve conversations by ID
  - `add_message_to_conversation()` - Add messages to existing conversations
  - `list_agent_conversations()` - List all agent conversations
  - `delete_conversation()` - Delete conversations
  - `find_conversation_by_messages()` - Find conversations by message content

- **Database Connection Management** (`orchestrator/backend/db.py`):
  - Connection pool management with asyncpg
  - Automatic schema verification and creation
  - Graceful degradation when database is unavailable
  - Environment-based configuration (ENABLE_DB_STORAGE flag)

- **Conversation Tracker** (`orchestrator/backend/conversation_tracker.py`):
  - Deterministic conversation ID generation from message hashes
  - Message entry creation with proper formatting
  - Integration with database storage

- **API Endpoints**:
  - Conversation deletion endpoint: `DELETE /v1/chat/completions/{conversation_id}`
  - Automatic conversation persistence on chat completion requests
  - Conversation ID returned in API responses

#### Testing Infrastructure
- **Test Scripts** (moved to `orchestrator/scripts/test/`):
  - `test_db_connection.py` - Comprehensive database connection and operation tests
  - `test_db_in_container.sh` - Container-based test wrapper
  - `test_api.sh` - API endpoint integration tests
  - `test_request.json` - Sample API request for testing

#### Database Utilities
- **Utility Scripts** (organized in `scripts/db/`):
  - `002_add_source_column.sql` - Migration script for adding source column to existing databases
  - `query_agent_chats.sql` - Query script for agent conversations
  - `query_all_chats.sql` - Query script for all conversations
  - `check_db.sh` - Quick database inspection script
  - `README.md` - Documentation for database utilities

#### Documentation
- Updated main `README.md` with database persistence features
- Created `orchestrator/scripts/test/README.md` with test script documentation
- Created `scripts/db/README.md` with database utility documentation
- Updated `orchestrator/TESTING.md` with new script paths and testing procedures
- **User Profiles**: Profiles for targeted component installation.
- **LLM Council**: Multi-model inference orchestrator.
- **Inference Concurrency**: Inference engine concurrency optimizations.

### Changed

#### Repository Organization
- **Script Organization**:
  - Moved SQL utility files from root to `scripts/db/` directory
  - Moved test scripts from `orchestrator/` to `orchestrator/scripts/test/` directory
  - Created logical directory structure for better maintainability

- **File Cleanup**:
  - Removed duplicate `check_agent.sql` file (consolidated with `check_agent_chats.sql`)
  - Organized temporary test files into appropriate directories
  - Updated all script paths in documentation

#### Configuration
- Added `ENABLE_DB_STORAGE` environment variable (default: `true`)
- Database connection uses same PostgreSQL instance as Open WebUI
- Automatic migration execution on service startup
- **Input and Output Hardening**: Security enhancements for CLI and UI inputs and outputs.

### Technical Details

#### Database Schema
The `chat` table structure:
- `id` (UUID) - Primary key, auto-generated
- `title` (TEXT) - Conversation title
- `chat` (JSONB) - Full conversation data with messages array
- `meta` (JSONB) - Additional metadata
- `source` (TEXT) - Source identifier ('openwebui' or 'agent')
- `created_at` (TIMESTAMP) - Creation timestamp
- `updated_at` (TIMESTAMP) - Auto-updated on changes
- `user_id` (TEXT) - Optional user identifier

Indexes created for performance:
- `idx_chat_source` - Index on source field
- `idx_chat_created_at` - Index on creation timestamp (DESC)
- `idx_chat_meta` - GIN index on metadata JSONB
- `idx_chat_user_id` - Partial index on user_id

#### Migration System
- Migrations are automatically executed on startup via `ensure_schema()`
- Migration files located in `orchestrator/backend/migrations/`
- Uses `IF NOT EXISTS` clauses for idempotent execution
- Graceful error handling for existing schemas

### Migration Guide

For existing installations upgrading to include database persistence:

1. **Automatic Migration**: The system will automatically create the schema on next startup if `ENABLE_DB_STORAGE=true`

2. **Manual Migration** (if needed):
   ```bash
   docker exec -i postgres psql -U ${POSTGRES_USER} -d ${POSTGRES_DATABASE} < orchestrator/backend/migrations/001_create_chat_table.sql
   ```

3. **Adding Source Column** (for databases created before source column was added):
   ```bash
   docker exec -i postgres psql -U ${POSTGRES_USER} -d ${POSTGRES_DATABASE} < scripts/db/002_add_source_column.sql
   ```

### Breaking Changes

None - This is a backward-compatible addition. Existing functionality remains unchanged.

### Deprecated

None

### Removed

- Removed duplicate `check_agent.sql` file (functionality preserved in `check_agent_chats.sql`)

### Fixed

- Fixed script paths in test scripts after reorganization
- Updated documentation references to reflect new script locations

### Security

- Database credentials are managed via environment variables
- Connection pooling with configurable pool size
- Graceful degradation when database is unavailable (service continues without persistence)
