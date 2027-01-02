---
name: building-block-dev-environment
description: Create, modify or delete the dev environment every other block is built and tested in: the devcontainer (.devcontainer/), the launcher scripts/dev.sh and the shared tool installer scripts/install-tools.sh. Use whenever the agent is about to add, change, pin, rename or remove a tool, a Dockerfile layer, a container env var or mount, or a launcher behavior (credentials, worktrees, start-up work). Not for application code, contracts, workflows other than reading copilot-setup-steps.yml, or Terraform. Logs the run to Datadog.
---

# building-block-dev-environment

The **dev environment** is the one place where tools, versions and credentials are defined, so that every other block builds and tests the same way on the host, in CI and for the cloud agent. Scope is exactly three things: `.devcontainer/` (Dockerfile, devcontainer.json, `.dockerignore`), `scripts/dev.sh` (the launcher) and `scripts/install-tools.sh` (the single source of tool versions, shared with `.github/workflows/copilot-setup-steps.yml`, which this skill reads but does not own).

## Conventions (stated, not assumed)
- **Pins:** every downloaded tool has an explicit version, a `<TOOL>_VERSION=` variable at the top of `install-tools.sh` used in its URL. Never `latest`. Renovate bumps these; a bump is a version edit only.
- **One installer:** the Dockerfile and the CI setup steps install tools only through `install-tools.sh <tool>` (no inline `apt`, `npm`, `pip`, `curl` installs there). A new tool is a new `install_<tool>` function plus its pin.
- **Layers:** one `RUN /tmp/install-tools.sh <one tool>` per layer, slow and rarely-changing tools first. The image rebuilds only when `.devcontainer/` or `install-tools.sh` changes; `.dockerignore` keeps the build context to what the image needs, so a new worktree reuses the cached image.
- **No secrets in the environment definition:** nothing in `.devcontainer/`, `dev.sh` or `install-tools.sh`; `.env*` and `secrets/` are gitignored. Credentials live in gitignored files under `secrets/` and are read inside the container (see `docs/secrets.md`); never print or `cat` them.
- **No empty or host-only settings:** devcontainer.json forwards no `${localEnv:X}` without a default (an empty `AWS_PROFILE` breaks `aws` and `terraform`) and bind-mounts nothing from the host home (it does not exist on every host).
- **One entry point:** every documented command runs as `scripts/dev.sh <cmd>`, from the main checkout or any `.worktrees/*`, with no per-worktree setup. The launcher resolves the main repo root, reuses its running container, maps the working directory and makes git work in worktrees (`GIT_DIR`/`GIT_WORK_TREE`). Docs never tell people to call the container CLI directly.
- **Warm path is minimal:** with the container already running, `dev.sh` does only the exec. Start-up work (Datadog key validation, GitHub token refresh, git identity) runs only when the container is created or `--refresh` is given.
- **Credentials in one step:** `dev.sh` sources `secrets/aws.secrets` inside the container (after dropping any empty `AWS_PROFILE`) for the command it runs, so `scripts/dev.sh aws ...` and `scripts/dev.sh terraform ...` work with no login step.
- APM is the one tool the CI setup steps install inline (checksum-verified, outside the checkout); it is not in the image.

Let `BB=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh` and `SKILL=building-block-dev-environment`.

**Run discipline (measured; earlier runs broke it):** the very first tool call of a run is the start log (step 1), before you read any file or write anything, so `duration_ms` covers the real work. Run start, checks and finish as three separate commands, never chained in one. Never run `checks.sh` without a real `"$trace"`.

1. **Start log:** `trace=$($BB start $SKILL "<Creating|Modifying|Deleting> dev environment: <change>")`. Use this one `$trace` for the whole run.
2. Make the change in `.devcontainer/`, `scripts/dev.sh` or `scripts/install-tools.sh` following the conventions above. A changed tool version changes only `install-tools.sh`. Do not rebuild the image unless `.devcontainer/` or `install-tools.sh` changed, and say in the summary whether a rebuild or `--recreate` is needed (it is host-only; the user coordinates it).
3. Run `.github/plugins/building-blocks/skills/building-block-dev-environment/checks.sh "$trace"`. On failure, fix and re-run until it passes. checks.sh logs each failed run itself because you pass it `"$trace"`; do not log failures yourself. Do not log a finish while still iterating. The live checks (tool versions match pins, network reachable, gitleaks) run in the container.
4. **Finish log, exactly once, after step 3 ends:** `$BB finish $SKILL "<same task text>" "$trace" finished` if checks pass, or `failed` only if you give up and report the failing checks.
5. Report what changed, whether a rebuild is required, and the `trace_guid`.
6. **Retrospective (required; a run without it is incomplete; after the finish log; nothing is logged):** follow `.github/plugins/skill-authoring/skills/building-block-skill/retrospective.md`: look back at the run for ways this skill could be faster (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) or better (ambiguous instructions, weak checks, missing eval cases). Propose improvements as GitHub issues with `.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-propose.sh` (list, then file or comment), never wait for or ask the user, and do not edit the skill yourself. If there are none, say `Retrospective: no improvements identified.` Your final message always ends with one line starting `Retrospective:` (filed issues, or none).
