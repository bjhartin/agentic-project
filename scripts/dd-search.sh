#!/usr/bin/env bash
# Search Datadog logs. Usage: scripts/dd-search.sh '<query>' [from=now-1h]
curl -s -m 20 -X POST "https://api.${DD_SITE:-datadoghq.com}/api/v2/logs/events/search" \
  -H "Content-Type: application/json" -H "DD-API-KEY: $DD_API_KEY" -H "DD-APPLICATION-KEY: $DD_APP_KEY" \
  -d "{\"filter\":{\"query\":\"$1\",\"from\":\"${2:-now-1h}\"},\"sort\":\"timestamp\",\"page\":{\"limit\":50}}" |
python3 -c "
import sys,json
d=json.load(sys.stdin)
if d.get('errors'): sys.exit(str(d['errors']))
for x in d['data']:
    a=x['attributes']; t=a['attributes']
    print(a['timestamp'][11:19], t.get('status'), a['message'][:70], '|', t.get('trace_guid'), t.get('skill'), t.get('branch'), t.get('user'))"
