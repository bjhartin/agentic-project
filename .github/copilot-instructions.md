# Project instructions

## Fastest feedback loops

Always seek the fastest feedback loop. Strategies:

1. **Don't redo work.** Build incrementally on stored state (e.g. one concern per Docker layer so only the failing step reruns; reuse caches, don't retry successes).
2. **Parallelize** independent work whenever possible.
3. **Batch user input.** Gather questions and permission requests into one request, preferably up-front.

## Environment

- The host is NixOS; all configuration is managed there. Prefer devcontainers to minimize host changes. For host config changes, collaborate with the session in the nixos space.
- **Copilot cloud agent (GitHub Actions runner; `GITHUB_ACTIONS=true`):** do not build or start the dev container. `.github/workflows/copilot-setup-steps.yml` has already installed the toolchain (JDK 21, sbt, bashunit, yq, jq, gitleaks, terraform, aws) via `scripts/install-tools.sh`; run everything directly. The firewall blocks third-party downloads, so do not try to install tools; if one is missing, report it instead.
- **Never make changes on the host; work only in the dev container** (except as the cloud agent above). If you are already inside it (`/.dockerenv` exists, cwd `/workspaces/agentic-project`), run everything directly; `scripts/dev.sh` and `devcontainer` are host-only launchers. From the host, run all builds, tests, terraform, scripts and API calls inside it (`scripts/dev.sh <cmd>`; `devcontainer` is only the host launcher behind it). Do not install tools or alter host config; if the host truly needs a change, ask the nixos session. The only host-side commands are the ones that start the container (`scripts/dev.sh`, `devcontainer up`, `docker build`) and git push/pull of the bind-mounted workspace.
- When running shell commands, especially development work in the dev container (builds, tests, etc.), use a sibling Herdr pane and `tee` (e.g. `cmd 2>&1 | tee /tmp/x.log`) so the user and the agent can both follow progress. Pipe to a file, `grep`, etc. as needed, but never swallow the live output (no bare `| tail`). Match on real output (e.g. an `echo DONE_$?` marker with `^` anchoring), not the echoed command line.
- Never commit secrets; see `docs/secrets.md`.

## Skills

- Some skills are **building-block skills**: they create foundational software building blocks (contracts, tests, endpoints, etc.).
- Building-block skills are named `building-block-*`, are invoked when the agent will create, modify or delete that kind of block, and log start/finish to Datadog with a per-run `trace_guid`.
- Every building-block skill must be created or changed using the `building-block-skill` skill, which enforces the standards (structure, evals, measurement, versioning).

## Languages
We want to minimize the number of languages in this project. Never add a new language (including for scripts, checks, or tooling) without asking the user first; prefer what is already here (Scala, Bash, YAML/JSON, HCL) and existing tools such as `yq`/`jq`.

## Git workflow
Always work on a branch (never directly on `main`) and commit small and often, locally; push only when the user says so. Never run bulk-discard commands (`git checkout .`, `git reset --hard`, `git clean`); revert a single file with `git checkout -- <path>`.

## Project overview

A workbench for **self-improving, measured building-block skills** (Scala 3, cats-effect, sbt, AWS, Datadog, Terraform). Repo: `bjhartin/agentic-project` (public).

Layout:
- `.github/plugin/marketplace.json`, `.github/plugins/` – the skill marketplace (`skill-authoring`: the `building-block-skill` meta skill; `building-blocks`: e.g. `building-block-openapi-contract`, `-scala-models`, `-scala-algebra`). `.github/copilot/settings.json` makes Copilot here use it.
- `evals/` – per-skill regression suites (`cases.md`, `scores.md`), run when a skill changes. Skill `checks.sh` validate the output of each skill run.
- `contracts/openapi/` – API contracts, published to GitHub Pages by `.github/workflows/pages.yml`. `src/` – Scala app.
- `infra/` – Terraform (`datadog/`, `github/` repo settings). `scripts/` – `dev.sh` (host launcher), `bin/copilot` (wrapper that loads `.env`), `dd-search.sh`, `bb-report.sh`. `docs/` – `secrets.md`, `todo.md`.

How we work:
- Everything through code (IaC, scripts, config); one PR per concern; squash-merge; the user says when to push/merge.
- Raising a PR includes iterating with the cloud agent: request the managed Copilot code review, read every comment, fix valid findings (or reject with a reason), reply on the threads, push, and re-request until a round has no new valid findings (cap 5 rounds). Merging stays with the user.
- Skills are changed only via `building-block-skill`: requirement → check → eval, version bump, CHANGELOG. Never edit a skill ad hoc.
- Each skill run logs start/finish (time, loops) to Datadog with `scripts/bb-log.sh`; `scripts/bb-report.sh` summarizes.
- Every building-block skill ends with a retrospective that files improvement proposals as GitHub issues via `scripts/bb-propose.sh` (never asking or waiting). The user approves one by assigning it to Copilot.
- Use git worktrees under `.worktrees/` (gitignored) when another session is using the main tree.
- Keep replies brief.
