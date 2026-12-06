# Secrets

- Nothing secret is committed. `.env*` (except `.env.example`) is gitignored; `gitleaks` runs in `.githooks/pre-commit` and should be added to CI.
- **AWS**: use SSO (`aws sso login --profile $AWS_PROFILE`); host `~/.aws` is mounted read-only. No long-lived keys.
- **Datadog**: `DD_API_KEY`/`DD_APP_KEY` come from the host environment (e.g. exported from a secret manager) into the container via `remoteEnv`.
- **GitHub**: `gh auth` on host; `GH_TOKEN` forwarded if set.
- Production: AWS Secrets Manager / SSM Parameter Store, fetched at runtime in `IO`.

## Workflow

`scripts/dev.sh` starts the container and runs Copilot in it (or any command: `scripts/dev.sh sbt test`).
It loads an optional gitignored `.env` (copy `.env.example`), adds `GH_TOKEN` from `gh auth token`, and
passes everything via `remoteEnv`. The store is pluggable: anything that can populate the host
environment works (sops-nix/agenix via the nixos session, `op run`, `pass`). Until a store is chosen, use `.env`.

AWS SSO: `~/.aws` is mounted read-only, so log in on the host (or in the container with a writable mount) before use.
