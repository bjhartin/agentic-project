#!/usr/bin/env bash
target=${REQUIRE_NETWORK_TARGET:-github.com}
if curl -sS --max-time 3 -o /dev/null -I "https://$target" 2>/dev/null; then exit 0; fi
echo "offline: $target" >&2
exit 1
