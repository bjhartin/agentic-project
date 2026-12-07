#!/usr/bin/env bash
# Emit a structured log line to Datadog for a building-block skill run.
#   bb-log.sh start               <skill> "<task>"                         -> prints a new trace_guid on stdout
#   bb-log.sh verification-failed <skill> "<task>"|- <trace_guid> ["<failing checks>"]   (logged by checks.sh via run-checks.sh; - = task from start)
#   bb-log.sh finish              <skill> "<task>" <trace_guid> [finished|failed]      (exactly once)
# Statuses: started, verification-failed, finished, failed.
# Measures (numeric, for percentiles): verification-failed lines carry `attempt` (1, 2, ...) and `elapsed_ms` since start;
# the finish line carries `duration_ms` (start to finish) and `loops` (number of failed verifications).
# Env: BB_USER (default: git user.name), BB_SESSION (optional; joins OTel spans), DD_API_KEY (required; read from the repo .env at call time), DD_SITE (default datadoghq.com),
#      PRODUCT (default: repo name), BB_STATE_DIR (default /tmp), BB_RETRY_DELAY (seconds between the 4 delivery attempts, default 3).
# Fast by design: only the state files are written inline; git/gh lookups and the HTTP call run detached, so the skill never waits on
# them. Delivery problems are appended to $BB_STATE_DIR/bb-log.errors and never block the skill.
set -u
state=${BB_STATE_DIR:-/tmp}

if [ "${1:-}" = __emit ]; then
  # Detached half: resolve repo metadata (PR cached per trace), build the payload and send it.
  # Secrets are read from the repo's gitignored .env on every call, so rotating a key needs no restart.
  env_file="$(git rev-parse --show-toplevel 2>/dev/null)/.env"; if [ -f "$env_file" ]; then set -a; . "$env_file"; set +a; fi
  pr_file="$state/bb-$BB_E_TRACE.pr"
  repo=$(basename "$(git remote get-url origin 2>/dev/null || git rev-parse --show-toplevel 2>/dev/null)" .git)
  branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)
  if [ -s "$pr_file" ]; then pr=$(cat "$pr_file"); else pr=$(timeout 10 gh pr view --json number -q .number 2>/dev/null || echo none); echo "$pr" > "$pr_file"; fi
  user=${BB_USER:-$(git config user.name 2>/dev/null || echo "${USER:-unknown}")}
  payload=$(jq -nc --arg verb "$BB_E_VERB" --arg task "$BB_E_TASK" --arg product "${PRODUCT:-$repo}" --arg repo "$repo" \
    --arg branch "$branch" --arg pr "$pr" --arg user "$user" --arg skill "$BB_E_SKILL" --arg trace "$BB_E_TRACE" --arg status "$BB_E_STATUS" \
    --arg extra "$BB_E_EXTRA" --arg session "${BB_SESSION:-}" \
    --argjson ts "$BB_E_NOW" --arg attempt "$BB_E_ATTEMPT" --arg elapsed "$BB_E_ELAPSED" --arg loops "$BB_E_LOOPS" \
    '[{timestamp: $ts, ddsource: "building-block-skill", service: "building-block-skills", message: "\($verb): \($task)", status: $status,
       product: $product, repo: $repo, branch: $branch, PR: $pr, user: $user, skill: $skill, trace_guid: $trace}
       + (if $session != "" then {session: $session} else {} end)
       + (if $attempt != "" then {attempt: ($attempt|tonumber)} else {} end)
       + (if $elapsed != "" and $status == "verification-failed" then {elapsed_ms: ($elapsed|tonumber)} else {} end)
       + (if $elapsed != "" and ($status == "finished" or $status == "failed") then {duration_ms: ($elapsed|tonumber), loops: ($loops|tonumber)} else {} end)
       + (if $extra != "" then {failing_checks: $extra} else {} end)]')
  if [ -n "${DD_API_KEY:-}" ]; then
    # Transient network failures (HTTP 000) happen; retry before giving up. Runs detached, so the wait costs the skill nothing.
    for attempt_no in 1 2 3 4; do
      code=$(curl -s -m 15 ${CURL_CACERT:+--cacert "$CURL_CACERT"} -o /dev/null -w '%{http_code}' -X POST \
        "https://http-intake.logs.${DD_SITE:-datadoghq.com}/api/v2/logs" \
        -H "Content-Type: application/json" -H "DD-API-KEY: $DD_API_KEY" -d "$payload")
      [ "$code" = 202 ] && break
      [ "$attempt_no" -lt 4 ] && sleep "${BB_RETRY_DELAY:-3}"
    done
    [ "$code" = 202 ] || echo "$(date -u +%FT%TZ) $BB_E_TRACE Datadog intake returned HTTP $code after 4 attempts (log not delivered)" >> "$state/bb-log.errors"
  else
    echo "$(date -u +%FT%TZ) $BB_E_TRACE DD_API_KEY not set (log not delivered)" >> "$state/bb-log.errors"
  fi
  exit 0
fi

mode=${1:?mode}; skill=${2:?skill}; task=${3:?task}
case "$skill" in building-block-*) ;; *) echo "bb-log: skill name must start with building-block-" >&2; exit 2;; esac

now=$(date +%s%3N)
extra=""; attempt=""; elapsed=""; loops=0
if [ "$mode" = start ]; then
  trace=$(cat /proc/sys/kernel/random/uuid)
  verb=Started; status=started
  : > "$state/bb-$trace.started"; printf '%s' "$task" > "$state/bb-$trace.task"; echo "$now" > "$state/bb-$trace.t0"
else
  trace=${4:?trace_guid}
  # One start and one finish per run: refuse unknown traces and any log after the finish.
  [ -e "$state/bb-$trace.started" ] || { echo "bb-log: unknown trace_guid $trace (no start recorded)" >&2; exit 3; }
  [ ! -e "$state/bb-$trace.finished" ] || { echo "bb-log: trace $trace already finished; not logging again" >&2; exit 4; }
  [ "$task" != - ] || task=$(cat "$state/bb-$trace.task" 2>/dev/null || echo unknown)  # "-" = task recorded at start
  t0=$(cat "$state/bb-$trace.t0" 2>/dev/null || echo "$now"); elapsed=$(( now - t0 ))
  loops=$(cat "$state/bb-$trace.attempts" 2>/dev/null || echo 0)
  case "$mode" in
    verification-failed)
      verb="Verification failed"; status=verification-failed; extra=${5:-}
      attempt=$(( loops + 1 )); echo "$attempt" > "$state/bb-$trace.attempts";;
    finish)
      status=${5:-finished}
      case "$status" in finished) verb=Finished;; failed) verb=Failed;; *) echo "bb-log: finish status must be finished|failed" >&2; exit 2;; esac
      : > "$state/bb-$trace.finished";;
    *) echo "bb-log: mode must be start|verification-failed|finish" >&2; exit 2;;
  esac
fi

export BB_E_TRACE=$trace BB_E_VERB=$verb BB_E_TASK=$task BB_E_SKILL=$skill BB_E_STATUS=$status BB_E_EXTRA=$extra \
  BB_E_ATTEMPT=$attempt BB_E_ELAPSED=$elapsed BB_E_LOOPS=$loops BB_E_NOW=$now
# Detach fully (own session, no inherited stdio) so the caller returns immediately and the send survives the caller exiting.
if command -v setsid >/dev/null 2>&1; then setsid -f "$0" __emit </dev/null >/dev/null 2>&1; else ("$0" __emit </dev/null >/dev/null 2>&1 &); fi
[ "$mode" = start ] && echo "$trace"
exit 0
