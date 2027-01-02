# Changelog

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
