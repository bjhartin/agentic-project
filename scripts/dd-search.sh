#!/usr/bin/env bash
# Search Datadog logs. Usage: scripts/dd-search.sh '<query>' [from=now-1h]
env_file="$(git rev-parse --show-toplevel 2>/dev/null)/.env"; if [ -f "$env_file" ]; then set -a; . "$env_file"; set +a; fi
curl -s -m 20 -X POST "https://api.${DD_SITE:-datadoghq.com}/api/v2/logs/events/search" \
  -H "Content-Type: application/json" -H "DD-API-KEY: $DD_API_KEY" -H "DD-APPLICATION-KEY: $DD_APP_KEY" \
  -d "$(jq -nc --arg q "$1" --arg from "${2:-now-1h}" '{filter: {query: $q, from: $from}, sort: "timestamp", page: {limit: 50}}')" |
jq -r 'if .errors then "\(.errors)" | halt_error(1) else .data[] | .attributes as $a | $a.attributes as $t
  | "\($a.timestamp[11:19]) \($t.status) \($a.message[:70]) | \($t.trace_guid) \($t.skill) \($t.branch) \($t.user)" end'
