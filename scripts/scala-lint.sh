#!/usr/bin/env bash
# Compile main and test sources once in sbt-tpolecat dev mode (warnings non-fatal)
# so every unused-import / discarded-value warning is listed in a single pass.
# Exit 0 = clean, 1 = warnings or errors found. CI (SBT_TPOLECAT_CI=true) stays strict.
set -uo pipefail

out=$(env -u SBT_TPOLECAT_CI SBT_TPOLECAT_DEV=true sbt -batch Test/compile 2>&1)
status=$?

printf '%s\n' "$out" | grep -E '^\[(warn|error)\]' | grep -vE '^\[(warn|error)\] *$' || true

if [ "$status" -ne 0 ] || printf '%s\n' "$out" | grep -qE '^\[warn\] -- '; then
  echo "scala-lint: FIX the above, then re-run until clean." >&2
  exit 1
fi
echo "scala-lint: clean"
