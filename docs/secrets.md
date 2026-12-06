# Secrets

- Nothing secret is committed. `.env*` (except `.env.example`) is gitignored; `gitleaks` runs in `.githooks/pre-commit` and should be added to CI.
- **AWS**: use SSO (`aws sso login --profile $AWS_PROFILE`); host `~/.aws` is mounted read-only. No long-lived keys.
- **Datadog**: `DD_API_KEY`/`DD_APP_KEY` come from the host environment (e.g. exported from a secret manager) into the container via `remoteEnv`.
- **GitHub**: `gh auth` on host; `GH_TOKEN` forwarded if set.
- Production: AWS Secrets Manager / SSM Parameter Store, fetched at runtime in `IO`.
