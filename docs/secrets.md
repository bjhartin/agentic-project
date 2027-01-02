# Secrets

- Nothing secret is committed. `.env*` (except `.env.example`) is gitignored; `gitleaks` runs in `.githooks/pre-commit` and should be added to CI.
- **AWS**: keys go in the gitignored `secrets/aws.secrets` (plain `KEY=value` lines, e.g. `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_REGION`). `scripts/dev.sh aws ...` sources it for that command only (never printed) and drops an empty `AWS_PROFILE`. Nothing is mounted from the host `~/.aws`. Use least-privilege keys; never commit them.
- **Datadog**: `DD_API_KEY`/`DD_APP_KEY` come from the host environment (e.g. exported from a secret manager) into the container via `remoteEnv`.
- **GitHub**: `gh auth` on host; `GH_TOKEN` forwarded if set.
- Production: AWS Secrets Manager / SSM Parameter Store, fetched at runtime in `IO`.

## Workflow

`scripts/dev.sh` creates the container and runs Copilot in it (or any command: `scripts/dev.sh sbt test`). Secrets live only in the gitignored `.env`; they are not in container env. Scripts (`bb-log.sh`, `dd-search.sh`, `bb-report.sh`) read `.env` on every call, so edits apply immediately. The `copilot` wrapper (`scripts/bin/copilot`, first on PATH) reads `.env` and sets the OTel env when Copilot starts, so after editing `.env` just restart Copilot; the container is never restarted. Copilot login: `dev.sh` writes the host `gh auth token` to gitignored `secrets/gh_token` (or set `GH_TOKEN` in `.env`); the wrapper reads it at start, so no in-container login. Git identity is set in the container's global git config by `dev.sh` from the host. Use `scripts/dev.sh --recreate` only when `.devcontainer/devcontainer.json` changes.
It loads an optional gitignored `.env` (copy `.env.example`), adds `GH_TOKEN` from `gh auth token`, and
sets everything as container env. The store is pluggable: anything that can populate the host
environment works (sops-nix/agenix via the nixos session, `op run`, `pass`). Until a store is chosen, use `.env`.

AWS: see the AWS bullet above; there is no SSO login flow and no `~/.aws` mount.
