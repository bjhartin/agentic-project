# agentic-project

Workbench for self-improving, measured Copilot skills; Scala 3 + cats-effect + sbt.

- `.devcontainer/` – JDK 21, sbt (coursier), AWS CLI, gh, Copilot CLI, gitleaks
- `.github/plugin/marketplace.json` + `plugins/` – skill marketplace (`copilot plugin marketplace add bjhartin/agentic-project`)
- `evals/` – measurement of skills
- `docs/secrets.md` – secrets handling

## Dev loop

Host docker is rootless, so the container runs as root (files stay owned by you on the host).

```bash
devcontainer up --workspace-folder .
GH_TOKEN=$(gh auth token) devcontainer exec --workspace-folder . copilot   # Copilot inside the container
devcontainer exec --workspace-folder . sbt test
```
