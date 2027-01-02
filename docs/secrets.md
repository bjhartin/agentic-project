# Secrets

- Nothing secret is committed. `.env*` (except `.env.example`) is gitignored; `gitleaks` runs in `.githooks/pre-commit` and should be added to CI.
- **AWS** (IAM Identity Center / SSO on the host; no long-lived keys):
  - One-time setup on the host (names only): add a profile to the host's `~/.aws/config`, e.g.
    ```
    [sso-session agentic]
    sso_start_url = https://<your-portal>.awsapps.com/start
    sso_region = <sso-region>
    sso_registration_scopes = sso:account:access

    [profile agentic]
    sso_session = agentic
    sso_account_id = 624205428500
    sso_role_name = <PermissionSetName>
    region = us-east-1
    ```
    Enabling SSO on the account (if not yet done): enable IAM Identity Center in the management account/region, create a user and a permission set (least privilege), assign it to account 624205428500, and note the portal start URL and region.
  - Each session: `aws sso login --profile agentic` on the host (profile name from `AWS_SSO_PROFILE` in `.env`, default `agentic`).
  - Then `scripts/dev.sh aws ...` / `scripts/dev.sh terraform ...` just work: `scripts/aws-env.sh` (host) turns the login into short-lived `AWS_*` variables (with `AWS_CREDENTIAL_EXPIRATION`) and `dev.sh` passes them to the container **as environment variables only**, for every command except the `copilot` agent, which never receives credentials. Not logged in: `aws`/`terraform` fail at once with `aws sso login --profile <name>`.
  - The SSO cache lives in the host `~/.aws`, which is **not mounted**, so nothing in the container can read long-lived secrets. Do not keep key files in the workspace: `secrets/aws.secrets` is no longer read; delete it (it is readable by container processes). CI can replace `aws-env.sh` with OIDC by emitting the same variables.
  - `aws-env.sh` refuses credentials without a session token and expiry, and never prints them.
- **Datadog**: `DD_API_KEY`/`DD_APP_KEY` come from the host environment (e.g. exported from a secret manager) into the container via `remoteEnv`.
- **GitHub**: `gh auth` on host; `GH_TOKEN` forwarded if set.
- Production: AWS Secrets Manager / SSM Parameter Store, fetched at runtime in `IO`.

## Workflow

`scripts/dev.sh` creates the container and runs Copilot in it (or any command: `scripts/dev.sh sbt test`). Secrets live only in the gitignored `.env`; they are not in container env. Scripts (`bb-log.sh`, `dd-search.sh`, `bb-report.sh`) read `.env` on every call, so edits apply immediately. The `copilot` wrapper (`scripts/bin/copilot`, first on PATH) reads `.env` and sets the OTel env when Copilot starts, so after editing `.env` just restart Copilot; the container is never restarted. Copilot login: `dev.sh` writes the host `gh auth token` to gitignored `secrets/gh_token` (or set `GH_TOKEN` in `.env`); the wrapper reads it at start, so no in-container login. Git identity is set in the container's global git config by `dev.sh` from the host. Use `scripts/dev.sh --recreate` only when `.devcontainer/devcontainer.json` changes.
It loads an optional gitignored `.env` (copy `.env.example`), adds `GH_TOKEN` from `gh auth token`, and
sets everything as container env. The store is pluggable: anything that can populate the host
environment works (sops-nix/agenix via the nixos session, `op run`, `pass`). Until a store is chosen, use `.env`.

AWS: see the AWS bullet above (SSO login on the host; credentials reach the container as env vars only; no `~/.aws` mount). Known gap: `secrets/gh_token` (the host's GitHub token) still sits in the workspace mount, so container processes can read it.
