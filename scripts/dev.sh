#!/usr/bin/env bash
# Start the devcontainer (creating it if needed) and run a command in it.
# Usage: scripts/dev.sh [--recreate] [cmd...]   (default: copilot)
# Nothing secret is container config. Secrets live in the gitignored .env, which is read each time a tool starts:
# scripts and this launcher read it per call, and the `copilot` wrapper (scripts/bin) reads it at every Copilot start.
# Changing .env therefore needs at most a Copilot restart, never a container restart. The container is only
# (re)created when .devcontainer/ changes: use --recreate (stops anything running in it).
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -f .env ]; then
  set -a; . ./.env; set +a
fi

# Already inside the container: .env is loaded above, just run the command.
if [ -f /.dockerenv ]; then
  if [ "${1:-}" = --recreate ]; then
    echo "--recreate must be run on the host (outside the container); the container can't recreate itself." >&2
    exit 1
  fi
  exec "${@:-copilot}"
fi

recreate=()
if [ "${1:-}" = --recreate ]; then recreate=(--remove-existing-container); shift; fi
mkdir -p "$HOME/.aws"

if [ -n "${AWS_PROFILE:-}" ]; then
  echo "AWS profile '$AWS_PROFILE': if calls fail, run 'aws sso login --profile $AWS_PROFILE' (in the container)." >&2
fi
for v in DD_API_KEY DD_APP_KEY; do
  [ -n "${!v:-}" ] || echo "note: $v is not set in .env (Datadog unavailable)" >&2
done
if [ -n "${DD_API_KEY:-}" ]; then
  code=$(curl -s -o /dev/null -w '%{http_code}' -H "DD-API-KEY: $DD_API_KEY" \
    "https://api.${DD_SITE:-datadoghq.com}/api/v1/validate" || true)
  [ "$code" = 200 ] || echo "warning: Datadog API key validation returned HTTP $code (check DD_API_KEY/DD_SITE in .env)" >&2
fi

# The host's GitHub login lives in the host keyring, so hand its token to the container via the gitignored secrets/ dir
# (inside the workspace mount, read by the copilot wrapper at start). Skipped if .env already sets a token.
if [ -z "${GH_TOKEN:-}${COPILOT_GITHUB_TOKEN:-}" ] && command -v gh >/dev/null; then
  mkdir -p secrets && (umask 077; gh auth token > secrets/gh_token 2>/dev/null) || rm -f secrets/gh_token
fi

devcontainer up --workspace-folder . "${recreate[@]}" >/dev/null
# Git identity is the container's global git config (read by git on every command, so changing it needs no restart).
# Set from the host's effective identity here; re-run this script to change it.
n=$(git config user.name || true); e=$(git config user.email || true)
[ -z "$n" ] || devcontainer exec --workspace-folder . git config --global user.name "$n"
[ -z "$e" ] || devcontainer exec --workspace-folder . git config --global user.email "$e"
exec devcontainer exec --workspace-folder . "${@:-copilot}"
