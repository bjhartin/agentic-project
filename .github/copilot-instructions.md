# Project instructions

## Fastest feedback loops

Always seek the fastest feedback loop. Strategies:

1. **Don't redo work.** Build incrementally on stored state (e.g. one concern per Docker layer so only the failing step reruns; reuse caches, don't retry successes).
2. **Parallelize** independent work whenever possible.
3. **Batch user input.** Gather questions and permission requests into one request, preferably up-front.

## Environment

- The host is NixOS; all configuration is managed there. Prefer devcontainers to minimize host changes. For host config changes, collaborate with the session in the nixos space.
- **Never make changes on the host; work only in the dev container.** If you are already inside it (`/.dockerenv` exists, cwd `/workspaces/agentic-project`), run everything directly; `scripts/dev.sh` and `devcontainer` are host-only launchers. From the host, run all builds, tests, terraform, scripts and API calls inside it (`scripts/dev.sh <cmd>` or `devcontainer exec --workspace-folder . <cmd>`). Do not install tools or alter host config; if the host truly needs a change, ask the nixos session. The only host-side commands are the ones that start the container (`scripts/dev.sh`, `devcontainer up`, `docker build`) and git push/pull of the bind-mounted workspace.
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
