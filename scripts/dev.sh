#!/usr/bin/env bash
# Start the devcontainer (creating it if needed) and run a command in it.
# Usage: scripts/dev.sh [--recreate] [cmd...]   (default: copilot)
# Secrets, git identity and Datadog/OTel settings are container env (see .devcontainer/devcontainer.json), fixed when the
# container is created from the host environment plus the gitignored .env; never baked into the image.
# After the first creation any shell or `copilot` started in the container already has them: this script is only needed
# to create the container, or to recreate it (--recreate) after changing .env or the identity.
set -euo pipefail
cd "$(dirname "$0")/.."

# Already inside the container: the environment is set, just run the command.
if [ -f /.dockerenv ]; then exec "${@:-copilot}"; fi

recreate=()
if [ "${1:-}" = --recreate ]; then recreate=(--remove-existing-container); shift; fi

if [ -f .env ]; then
  set -a; . ./.env; set +a
fi
export BB_USER="${BB_USER:-$(git config user.name 2>/dev/null || gh api user -q .login)}"
export GH_TOKEN="${GH_TOKEN:-$(gh auth token)}"
GIT_AUTHOR_NAME="$(git config user.name || true)"; GIT_AUTHOR_EMAIL="$(git config user.email || true)"
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL
mkdir -p "$HOME/.aws"

if [ -n "${AWS_PROFILE:-}" ]; then
  echo "AWS profile '$AWS_PROFILE': if calls fail, run 'aws sso login --profile $AWS_PROFILE' (in the container)." >&2
fi
for v in DD_API_KEY DD_APP_KEY; do
  [ -n "${!v:-}" ] || echo "note: $v is not set (Datadog unavailable)" >&2
done
if [ -n "${DD_API_KEY:-}" ]; then
  code=$(curl -s -o /dev/null -w '%{http_code}' -H "DD-API-KEY: $DD_API_KEY" \
    "https://api.${DD_SITE:-datadoghq.com}/api/v1/validate" || true)
  [ "$code" = 200 ] || echo "warning: Datadog API key validation returned HTTP $code (check DD_API_KEY/DD_SITE)" >&2
fi

devcontainer up --workspace-folder . "${recreate[@]}" >/dev/null
# Env is container-level, so any plain `devcontainer exec` session already has it.
exec devcontainer exec --workspace-folder . "${@:-copilot}"
