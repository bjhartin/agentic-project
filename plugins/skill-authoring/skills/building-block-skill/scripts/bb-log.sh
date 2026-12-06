#!/usr/bin/env bash
# Emit a structured start/finish log line to Datadog for a building-block skill run.
#   bb-log.sh start  <skill> "<task>"                      -> prints a new trace_guid on stdout
#   bb-log.sh finish <skill> "<task>" <trace_guid> [ok|error]
# Env: BB_USER (human user; set by scripts/dev.sh), DD_API_KEY (required), DD_SITE (default datadoghq.com), PRODUCT (default: repo name).
# Logging failures never block the skill: warn on stderr and exit 0.
set -u
mode=${1:?mode}; skill=${2:?skill}; task=${3:?task}
case "$skill" in building-block-*) ;; *) echo "bb-log: skill name must start with building-block-" >&2; exit 2;; esac

state=${BB_STATE_DIR:-/tmp}
if [ "$mode" = start ]; then
  trace=$(cat /proc/sys/kernel/random/uuid)
  verb=Started; status=started
  : > "$state/bb-$trace.started"
else
  trace=${4:?trace_guid}; verb=Finished; status=${5:-ok}
  # One start and one finish per run: refuse unknown traces and duplicate finishes.
  [ -e "$state/bb-$trace.started" ] || { echo "bb-log: unknown trace_guid $trace (no start recorded)" >&2; exit 3; }
  [ ! -e "$state/bb-$trace.finished" ] || { echo "bb-log: trace $trace already finished; not logging again" >&2; exit 4; }
  : > "$state/bb-$trace.finished"
fi

repo=$(basename "$(git remote get-url origin 2>/dev/null || git rev-parse --show-toplevel 2>/dev/null)" .git)
branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)
pr=$(gh pr view --json number -q .number 2>/dev/null || echo none)
user=${BB_USER:-$(git config user.name 2>/dev/null || echo "${USER:-unknown}")}
product=${PRODUCT:-$repo}

payload=$(python3 - "$verb" "$task" "$product" "$repo" "$branch" "$pr" "$user" "$skill" "$trace" "$status" <<'PY'
import json, sys
verb, task, product, repo, branch, pr, user, skill, trace, status = sys.argv[1:]
print(json.dumps([{
    "ddsource": "building-block-skill", "service": "building-block-skills",
    "message": f"{verb}: {task}", "status": status,
    "product": product, "repo": repo, "branch": branch, "PR": pr,
    "user": user, "skill": skill, "trace_guid": trace,
}]))
PY
)

if [ -n "${DD_API_KEY:-}" ]; then
  code=$(curl -s -m 15 ${CURL_CACERT:+--cacert "$CURL_CACERT"} -o /dev/null -w '%{http_code}' -X POST \
    "https://http-intake.logs.${DD_SITE:-datadoghq.com}/api/v2/logs" \
    -H "Content-Type: application/json" -H "DD-API-KEY: $DD_API_KEY" -d "$payload")
  [ "$code" = 202 ] || echo "bb-log: Datadog intake returned HTTP $code (log not delivered)" >&2
else
  echo "bb-log: DD_API_KEY not set (log not delivered)" >&2
fi
[ "$mode" = start ] && echo "$trace"
exit 0
