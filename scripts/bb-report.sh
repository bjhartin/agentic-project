#!/usr/bin/env bash
# Measure building-block skill runs from Datadog logs (finish lines carry duration_ms and loops).
# Usage: scripts/bb-report.sh <report> [arg] [from=now-7d]
#   skill-time   [skill]  duration percentiles (ms) per skill        "how long does skill X take?"
#   skill-loops  [skill]  loops percentiles per skill                "how many loops does skill X need?"
#   pr           <PR>     total time, runs and loops for a PR        "how much time did copilot spend on PR X?"
#   runs         [skill] [PR]  one row per trace_guid: duration and loops   "loops per task"
# Needs DD_API_KEY and DD_APP_KEY. Only finished/failed lines count; `failed` runs are included.
env_file="$(git rev-parse --show-toplevel 2>/dev/null)/.env"; if [ -f "$env_file" ]; then set -a; . "$env_file"; set +a; fi
set -euo pipefail
report=${1:?report: skill-time|skill-loops|pr|runs}; arg=${2:-}; from=${3:-now-7d}
site=${DD_SITE:-datadoghq.com}
call() { # call <endpoint> <json body>
  curl -s -m 30 -X POST "https://api.$site/api/v2/logs/$1" -H "Content-Type: application/json" \
    -H "DD-API-KEY: $DD_API_KEY" -H "DD-APPLICATION-KEY: $DD_APP_KEY" -d "$2"
}
agg() { # agg <query> <group_by> <measure> ... prints one row per group
  local q=$1 by=$2 m=$3
  call analytics/aggregate "$(jq -nc --arg q "$q" --arg from "$from" --arg by "$by" --arg m "$m" '{
    filter: {query: $q, from: $from}, group_by: [{facet: $by, limit: 100}],
    compute: ([{aggregation: "count", type: "total"}] + [("pc50","pc90","pc99","max","sum") as $a | {aggregation: $a, metric: $m, type: "total"}])}')" |
  jq -r 'if .errors then (.errors | tostring | halt_error(1)) else (.data.buckets[] | [(.by | to_entries[0].value), (.computes | to_entries | sort_by(.key) | map(.value // 0 | floor))] | flatten | @tsv) end'
}
q="@status:(finished OR failed)"
case "$report" in
  skill-time|skill-loops)
    m=@duration_ms; [ "$report" = skill-loops ] && m=@loops
    [ -z "$arg" ] || q="$q @skill:$arg"
    echo -e "skill\tcount\tp50\tp90\tp99\tmax\tsum  ($m)"
    agg "$q" @skill "$m";;
  pr)
    echo -e "PR\tcount\tp50\tp90\tp99\tmax\tsum  (@duration_ms)"
    agg "$q @PR:${arg:?PR number}" @PR @duration_ms;;
  runs)
    [ -z "$arg" ] || q="$q @skill:$arg"; [ -z "${4:-}" ] || q="$q @PR:$4"
    echo -e "trace_guid\tduration_ms\tloops\tstatus"
    call events/search "$(jq -nc --arg q "$q" --arg from "$from" '{filter: {query: $q, from: $from}, sort: "timestamp", page: {limit: 200}}')" |
      jq -r '.data[].attributes.attributes | [.trace_guid, .duration_ms, .loops, .status] | @tsv';;
  *) echo "unknown report $report" >&2; exit 2;;
esac
