#!/usr/bin/env bash
# The one connectivity probe for everything that needs the network (live checks, dev.sh). Exit 0 when online; when
# offline print one line 'offline: <target>' to stderr and exit 1, within a few seconds. The result is cached for 60s so
# a run with many network steps probes once. Usage: scripts/require-network.sh   (target: $REQUIRE_NETWORK_TARGET)
target=${REQUIRE_NETWORK_TARGET:-github.com}
cache="${TMPDIR:-/tmp}/require-network-$(id -u)-${target//[^A-Za-z0-9.-]/_}"
if [ -f "$cache" ] && [ -n "$(find "$cache" -mmin -1 2>/dev/null)" ]; then
  state=$(<"$cache")
else
  if curl -sS --max-time 3 -o /dev/null -I "https://$target" 2>/dev/null; then state=online; else state=offline; fi
  echo "$state" > "$cache"
fi
[ "$state" = online ] && exit 0
echo "offline: $target" >&2
exit 1
