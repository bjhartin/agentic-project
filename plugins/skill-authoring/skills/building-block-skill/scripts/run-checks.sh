#!/usr/bin/env bash
# Launcher used by every skill's checks.sh: runs its bashunit tests and, on failure, logs verification-failed.
# Usage (from a skill's checks.sh): run-checks.sh <checks.sh> <trace_guid> [target ...]
# The trace_guid is required so a failed run is always attributed to the right run.
checks=${1:?checks file}; shift
trace=${1:-}
[[ "$trace" =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ ]] || { echo "usage: checks.sh <trace_guid> [target ...]  (trace_guid from bb-log.sh start)" >&2; exit 2; }
shift
export CHECK_TARGETS="${*:-${CHECK_TARGETS:-}}"
skill=$(basename "$(dirname "$(realpath "$checks")")")
out=$(mktemp); trap 'rm -f "$out"' EXIT
bashunit "$checks" 2>&1 | tee "$out"; rc=${PIPESTATUS[0]}
if [ "$rc" -ne 0 ]; then
  names=$(sed 's/\x1b\[[0-9;]*m//g' "$out" | grep -E '^. (Failed|Error)' | sed 's/^[^:]*: //' | paste -sd ';' -)
  "$(dirname "$0")/bb-log.sh" verification-failed "$skill" - "$trace" "${names:-checks failed}" || true
fi
exit "$rc"
