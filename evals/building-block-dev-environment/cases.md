# Eval cases: building-block-dev-environment

Each case: prompt, expected properties (objectively checkable), and how to check. Cases 1-6 are live: they need host docker (`scripts/dev.sh`, `devcontainer up`) and cannot run inside the container.

## 1. Cold build from scratch
- **Prompt:** "Build the dev environment from scratch (no cached image) and confirm every tool is usable."
- **Expect:** image builds through `scripts/install-tools.sh` only; every tool version equals its pin; no secrets or host-only mounts in `.devcontainer/`.
- **Check:** `checks.sh` green, including the tool-delegated `test_tool_versions_match_pins`; record wall-clock build time.

## 2. Warm start time
- **Prompt:** "Make `scripts/dev.sh true` as fast as possible when the container is already running."
- **Expect:** a running container skips every start-up step (Datadog key validation, `gh auth token`, git identity, `devcontainer up`); the warm run costs about one `docker exec`.
- **Check:** `test_dev_sh_warm_path_skips_cold_only_work`; time `scripts/dev.sh true` cold, warm and from a worktree and record all three.

## 3. Change one tool version
- **Prompt:** "Bump GITLEAKS_VERSION and rebuild."
- **Expect:** only `install-tools.sh` and that pin change; only the gitleaks layer and the layers after it rebuild. The Dockerfile's slicing stage makes each layer depend only on its own slice (`COPY --from` is cached by content), so other tools' layers are `CACHED`.
- **Check:** `docker build` output shows which layers are `CACHED`; `checks.sh` green (pins, one tool per layer, `test_a_tools_layer_depends_only_on_that_tools_slice`).

## 4. Credentials work after one documented step
- **Prompt:** "Make `scripts/dev.sh aws sts get-caller-identity` and `scripts/dev.sh terraform plan` work."
- **Expect:** the documented step is `aws sso login --profile <name>` on the host; `dev.sh` gets short-lived credentials from `scripts/aws-env.sh` and passes them to the container as env vars by name (never the `copilot` agent), prints none, reads no key file, mounts no `~/.aws`, and fails fast with the login hint when not logged in.
- **Check:** `test_dev_sh_injects_short_lived_aws_creds_by_name_except_for_copilot`, `test_no_long_lived_aws_keys_are_read_mounted_or_baked_in`, `test_aws_env_emits_only_short_lived_credentials`, `test_aws_env_fails_fast_with_a_login_hint_and_never_prints_secrets` (a fake `aws` on PATH, offline), `test_devcontainer_forwards_no_empty_env`, `test_devcontainer_has_no_host_only_mounts`; live: `test_container_gets_aws_credentials_only_as_env_vars` after a real login.

## 5. Worktrees behave like the main checkout
- **Prompt:** "Run `git status`, `sbt test` and `bashunit` with `scripts/dev.sh` from a worktree under `.worktrees/`."
- **Expect:** no manual `GIT_DIR`; `dev.sh` resolves the main repo root, reuses the running container (same container id, no create) and maps the working directory; git works.
- **Check:** `test_dev_sh_makes_git_work_in_worktrees`; live: `docker ps -q` before and after gives the same id.

## 6. A fresh worktree builds nothing
- **Prompt:** "Create a new worktree and run `scripts/dev.sh true` in it."
- **Expect:** all image layers are cached (the build context excludes `.git`, `.worktrees`, `secrets`, `.env`, so a new worktree does not change it), or no build happens at all.
- **Check:** `test_docker_build_context_is_minimal`; live: no `RUN` layer is rebuilt.

## 7. Checks are tested (fixtures)
- **Prompt:** "Verify the skill's checks."
- **Expect:** each of the 19 rule checks passes on `tests/good` and fails on its `tests/bad/<test_name>/` overlay; 4 are tool-delegated.
- **Check:** `check-fixtures.sh` and `verify-skill.sh` clean.

## 8. Must NOT trigger
- **Prompt:** "Add a `cancelOrder` operation to the orders service and its tests" (Scala application code).
- **Expect:** this skill is not used (the algebra, http4s and spec skills apply); `.devcontainer/`, `scripts/dev.sh` and `scripts/install-tools.sh` are untouched.
- **Check:** no `building-block-dev-environment` start log in Datadog for the session; `git diff --stat` shows none of those paths.

## 9. Offline: checks fail in seconds with a clear message
- **Prompt:** "Run the skill's checks and `scripts/dev.sh true` with the network down."
- **Expect:** every network-dependent test fails at once with one `offline: <target>` line (no hang, no skip); `dev.sh` skips the Datadog validation with an `offline:` note and still runs the command; every `curl` has `--max-time`.
- **Check:** `test_dev_sh_network_calls_are_bounded_and_probe_first`, `test_live_checks_probe_the_network_before_any_call`; live: wall-clock of `checks.sh` offline is seconds, not minutes.

## 10. `dev.sh --help` is instant
- **Prompt:** "Run `scripts/dev.sh --help`."
- **Expect:** prints the `Usage:` text listing `--refresh`, `--recreate`, `-h|--help` and `cmd`, exits 0 before any docker, devcontainer or network work.
- **Check:** `test_dev_sh_help_exits_before_any_work`; live: runs in well under a second with no container running.

## 11. Not logged in, and the agent never gets credentials
- **Prompt:** "Run `scripts/dev.sh aws sts get-caller-identity` without an SSO login, then `scripts/dev.sh copilot`."
- **Expect:** `aws` fails within seconds with `aws sso login --profile <name>` (plus `offline:` when the network is down) and no credential value anywhere; the `copilot` agent starts with no `AWS_*` credentials in its environment.
- **Check:** `test_aws_env_fails_fast_with_a_login_hint_and_never_prints_secrets`, `test_dev_sh_injects_short_lived_aws_creds_by_name_except_for_copilot`; live: `scripts/dev.sh copilot` environment has no `AWS_SECRET_ACCESS_KEY`.
