# Changelog

## 0.3.0
- AWS credentials: short-lived SSO credentials from the host via the one helper `scripts/aws-env.sh` (`export AWS_*` contract with session token and expiry; long-lived keys refused), passed by `dev.sh` to the container as env vars by name for every command except `copilot`; `secrets/aws.secrets` is no longer read; `aws`/`terraform` fail fast with `aws sso login --profile <name>`. Replaces `test_dev_sh_loads_aws_secrets_without_printing_them` with `test_dev_sh_injects_short_lived_aws_creds_by_name_except_for_copilot`, `test_no_long_lived_aws_keys_are_read_mounted_or_baked_in`, `test_aws_env_emits_only_short_lived_credentials`, `test_aws_env_fails_fast_with_a_login_hint_and_never_prints_secrets` (fake `aws` on PATH) and live `test_container_gets_aws_credentials_only_as_env_vars` -> evals 4, 11.
- Scope gains `scripts/aws-env.sh`.

## 0.2.0
- Fail fast offline: one probe `scripts/require-network.sh`; live tests start with `offline && return`; `dev.sh` probes before its Datadog call and every `curl` has `--max-time` -> `test_dev_sh_network_calls_are_bounded_and_probe_first`, `test_live_checks_probe_the_network_before_any_call` -> eval 9.
- Layer isolation: the Dockerfile cuts `install-tools.sh --slices` in a first stage and each tool layer copies only its slice (`COPY --from` is content-cached), so a pin bump rebuilds one layer -> `test_dockerfile_has_one_tool_per_layer` (reworked), `test_a_tools_layer_depends_only_on_that_tools_slice`, `test_image_and_ci_install_only_through_install_tools` (reworked) -> eval 3.
- `dev.sh -h|--help` prints usage and exits before any work -> `test_dev_sh_help_exits_before_any_work` -> eval 10.
- Scope gains `scripts/require-network.sh`.

## 0.1.0
- Initial skill. Scope: `.devcontainer/`, `scripts/dev.sh`, `scripts/install-tools.sh`. Requirement -> check -> eval:
- Explicit tool pins (no `latest`) -> `test_every_tool_download_is_pinned_to_an_explicit_version` -> eval 1, 3.
- Image and CI share pins via `install-tools.sh` only -> `test_image_and_ci_install_only_through_install_tools` -> eval 1.
- One tool per Dockerfile layer -> `test_dockerfile_has_one_tool_per_layer` -> eval 3.
- New worktrees reuse the cached image -> `test_docker_build_context_is_minimal` -> eval 6.
- No secrets; `secrets/` and `.env` gitignored -> `test_no_secrets_in_the_dev_environment_files`, `test_secrets_and_env_files_are_gitignored`, tool-delegated `test_gitleaks_finds_no_secrets` -> eval 4.
- No empty forwarded env, no host-only mounts -> `test_devcontainer_forwards_no_empty_env`, `test_devcontainer_has_no_host_only_mounts` -> eval 4.
- Every documented command goes through `scripts/dev.sh` -> `test_dev_sh_runs_any_command_and_docs_use_it` -> eval 5.
- Git works in worktrees without manual setup -> `test_dev_sh_makes_git_work_in_worktrees` -> eval 5.
- Warm path is one exec -> `test_dev_sh_warm_path_skips_cold_only_work` -> eval 2.
- One-step credentials -> `test_dev_sh_loads_aws_secrets_without_printing_them` -> eval 4.
- Live: tool versions match pins, DNS and registries reachable -> tool-delegated -> eval 1.
