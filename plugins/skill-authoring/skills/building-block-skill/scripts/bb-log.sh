#!/usr/bin/env bash
# Emit a structured log line to Datadog for a building-block skill run.
#   bb-log.sh start               <skill> "<task>"                         -> prints a new trace_guid on stdout
#   bb-log.sh verification-failed <skill> "<task>"|- <trace_guid> ["<failing checks>"]   (logged by checks.sh via run-checks.sh; - = task from start)
#   bb-log.sh finish              <skill> "<task>" <trace_guid> [finished|failed]      (exactly once)
# Statuses logged: started, verification-failed, finished, failed. verification-failed lines carry `attempt`.
# Env: BB_USER (human user; set by scripts/dev.sh), DD_API_KEY (required), DD_SITE (default datadoghq.com), PRODUCT (default: repo name).
# Logging failures never block the skill: warn on stderr and exit 0.
set -u
mode=${1:?mode}; skill=${2:?skill}; task=${3:?task}
case "$skill" in building-block-*) ;; *) echo "bb-log: skill name must start with building-block-" >&2; exit 2;; esac

state=${BB_STATE_DIR:-/tmp}
extra=""; attempt=""
if [ "$mode" = start ]; then
  trace=$(cat /proc/sys/kernel/random/uuid)
  verb=Started; status=started
  : > "$state/bb-$trace.started"; printf '%s' "$task" > "$state/bb-$trace.task"
else
  trace=${4:?trace_guid}
  # One start and one finish per run: refuse unknown traces and any log after the finish.
  [ -e "$state/bb-$trace.started" ] || { echo "bb-log: unknown trace_guid $trace (no start recorded)" >&2; exit 3; }
  [ ! -e "$state/bb-$trace.finished" ] || { echo "bb-log: trace $trace already finished; not logging again" >&2; exit 4; }
  [ "$task" != - ] || task=$(cat "$state/bb-$trace.task" 2>/dev/null || echo unknown)  # "-" = task recorded at start
  case "$mode" in
    verification-failed)
      verb="Verification failed"; status=verification-failed; extra=${5:-}
      attempt=$(( $(cat "$state/bb-$trace.attempts" 2>/dev/null || echo 0) + 1 )); echo "$attempt" > "$state/bb-$trace.attempts";;
    finish)
      status=${5:-finished}
      case "$status" in finished) verb=Finished;; failed) verb=Failed;; *) echo "bb-log: finish status must be finished|failed" >&2; exit 2;; esac
      : > "$state/bb-$trace.finished";;
    *) echo "bb-log: mode must be start|verification-failed|finish" >&2; exit 2;;
  esac
fi

repo=$(basename "$(git remote get-url origin 2>/dev/null || git rev-parse --show-toplevel 2>/dev/null)" .git)
branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)
pr=$(gh pr view --json number -q .number 2>/dev/null || echo none)
user=${BB_USER:-$(git config user.name 2>/dev/null || echo "${USER:-unknown}")}
product=${PRODUCT:-$repo}

payload=$(jq -nc --arg verb "$verb" --arg task "$task" --arg product "$product" --arg repo "$repo" \
  --arg branch "$branch" --arg pr "$pr" --arg user "$user" --arg skill "$skill" --arg trace "$trace" --arg status "$status" --arg extra "$extra" --arg attempt "$attempt" --arg session "${BB_SESSION:-}" \
  '[{ddsource: "building-block-skill", service: "building-block-skills", message: "\($verb): \($task)", status: $status,
     product: $product, repo: $repo, branch: $branch, PR: $pr, user: $user, skill: $skill, trace_guid: $trace}
     + (if $session != "" then {session: $session} else {} end)
     + (if $attempt != "" then {attempt: ($attempt|tonumber)} else {} end)
     + (if $extra != "" then {failing_checks: $extra} else {} end)]')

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
