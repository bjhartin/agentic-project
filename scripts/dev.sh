#!/usr/bin/env bash
# Start the devcontainer with secrets injected from the host, then run a command in it.
# Usage: scripts/dev.sh [cmd...]   (default: copilot)
# Secrets come from the host environment and an optional gitignored .env; they are never baked into the image.
set -euo pipefail
cd "$(dirname "$0")/.."

# Copilot CLI OpenTelemetry -> Datadog direct OTLP intake (API key only; no Agent or collector). Off without DD_API_KEY.
# bb.session ties these traces to the bb-log.sh lines of the same run (bb-log adds `session`).
otel_env() {
  [ -n "${DD_API_KEY:-}" ] || return 0
  local site=${DD_SITE:-datadoghq.com} session=${BB_SESSION:-$(cat /proc/sys/kernel/random/uuid)}
  printf '%s\n' "BB_SESSION=$session" COPILOT_OTEL_ENABLED=true OTEL_SERVICE_NAME=copilot-cli \
    "OTEL_RESOURCE_ATTRIBUTES=bb.session=$session,bb.user=${BB_USER:-unknown},bb.repo=agentic-project,deployment.environment=dev" \
    OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf \
    "OTEL_EXPORTER_OTLP_TRACES_ENDPOINT=https://otlp.$site/v1/traces" \
    "OTEL_EXPORTER_OTLP_TRACES_HEADERS=dd-api-key=$DD_API_KEY,dd-otel-span-mapping={span_name_as_resource_name: true},compute_stats=true" \
    "OTEL_EXPORTER_OTLP_METRICS_ENDPOINT=https://otlp.$site/v1/metrics" \
    "OTEL_EXPORTER_OTLP_METRICS_HEADERS=dd-api-key=$DD_API_KEY"
}

# Already inside the container (secrets and BB_USER are already in the environment): just run the command.
if [ -f /.dockerenv ]; then mapfile -t OTEL < <(otel_env); exec env "${OTEL[@]}" "${@:-copilot}"; fi

if [ -f .env ]; then
  set -a; . ./.env; set +a
fi
export BB_USER="${BB_USER:-$(git config user.name 2>/dev/null || gh api user -q .login)}"
export GH_TOKEN="${GH_TOKEN:-$(gh auth token)}"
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

devcontainer up --workspace-folder . >/dev/null
# The container has no git identity of its own: pass the host's so commits made in it are attributed to you.
GIT_ID=()
n=$(git config user.name || true); e=$(git config user.email || true)
[ -z "$n" ] || GIT_ID+=("GIT_AUTHOR_NAME=$n" "GIT_COMMITTER_NAME=$n")
[ -z "$e" ] || GIT_ID+=("GIT_AUTHOR_EMAIL=$e" "GIT_COMMITTER_EMAIL=$e")
mapfile -t OTEL < <(otel_env)
exec devcontainer exec --workspace-folder . env "${GIT_ID[@]}" "${OTEL[@]}" "${@:-copilot}"
