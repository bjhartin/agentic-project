# agentic-project

Workbench for self-improving, measured Copilot skills; Scala 3 + cats-effect + sbt.

- `.devcontainer/` – JDK 21, sbt (coursier), AWS CLI, gh, Copilot CLI, gitleaks
- `.github/plugin/marketplace.json` + `.github/plugins/` – skill marketplace (`copilot plugin marketplace add bjhartin/agentic-project`); `.github/copilot/settings.json` makes Copilot in this repo (CLI and cloud) use it automatically
- `codegen/openapi/` – mustache templates that turn contracts into Scala models, codecs and Arbitraries at build time (`building-block-scala-models`)
- `docs/approach.md` – how measured, self-improving building-block skills work (change loop, checks, evals, metrics, retrospective)
- `docs/building-blocks.md` – diagram of how the building blocks depend on each other
- `docs/handoff.md` – working agreements, Scala conventions and current state for sessions picking this up
- `evals/` – measurement of skills
- `docs/secrets.md` – secrets handling

## Dev loop

Host docker is rootless, so the container runs as root (files stay owned by you on the host).

```bash
scripts/dev.sh                  # Copilot inside the container
scripts/dev.sh sbt test         # any command; works the same from the main checkout and from any .worktrees/* dir
```

One container serves the main checkout and all worktrees, so a new worktree needs no build and no setup. AWS: log in on the host with `aws sso login --profile agentic` (IAM Identity Center); `scripts/dev.sh aws ...` and `scripts/dev.sh terraform ...` then get short-lived credentials as env vars (never the `copilot` agent). See `docs/secrets.md` for the profile setup.

## API contracts

OpenAPI contracts live in `contracts/openapi/`. A workflow renders them to HTML and publishes them on every merge to `main`; nothing generated is committed.

- Published docs: https://bjhartin.github.io/agentic-project/
- Orders service: https://bjhartin.github.io/agentic-project/orders.html
- Contracts are authored and checked by the `building-block-openapi-contract` skill.

## AI metrics

Skill runs log time and loops to Datadog (`scripts/bb-log.sh`), and Copilot CLI sends OpenTelemetry traces (tokens, tools, cost).

- Dashboard (pick a PR, last 7 days): https://app.datadoghq.com/dashboard/x2z-35w-8hq/copilot-building-block-skills?from_ts=1795991637000&to_ts=1796596437000&live=true
- Skill logs (last 7 days): https://app.datadoghq.com/logs?query=%40skill%3Abuilding-block-%2A&from_ts=1795991637000&to_ts=1796596437000&live=true
- Copilot traces (set the time range to 7d; the link defaults to 15 minutes): https://app.datadoghq.com/apm/traces?query=service%3Acopilot-cli
- Metrics `bb.skill.*` and the dashboard are defined in `infra/datadog/`.
- Command-line rollups: `scripts/bb-report.sh` (skill percentiles, per-PR time).
