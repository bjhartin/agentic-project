#!/usr/bin/env bash
# Launcher used by every skill's checks.sh: runs its bashunit tests and, on failure, logs verification-failed.
# Usage (from a skill's checks.sh): run-checks.sh <checks.sh> <trace_guid|none> [target ...]
# The trace_guid is required so a failed run is always attributed to the right run; `none` skips logging (manual runs).
checks=${1:?checks file}; shift
trace=${1:-}
[ -n "$trace" ] || { echo "usage: checks.sh <trace_guid|none> [target ...]  (trace_guid from bb-log.sh start; none = don't log)" >&2; exit 2; }
shift
export CHECK_TARGETS="${*:-${CHECK_TARGETS:-}}"
skill=$(basename "$(dirname "$(realpath "$checks")")")
out=$(mktemp); trap 'rm -f "$out"' EXIT
bashunit "$checks" 2>&1 | tee "$out"; rc=${PIPESTATUS[0]}
if [ "$rc" -ne 0 ] && [ "$trace" != none ]; then
  names=$(sed 's/\x1b\[[0-9;]*m//g' "$out" | grep -E '^. (Failed|Error)' | sed 's/^[^:]*: //' | paste -sd ';' -)
  "$(dirname "$0")/bb-log.sh" verification-failed "$skill" - "$trace" "${names:-checks failed}" || true
fi
exit "$rc"
