#!/usr/bin/env bash
# Tests run by CI (pr-checks and main-checks workflows): sbt test, then bashunit.
set -euo pipefail
cd "$(dirname "$0")/.."

sbt test

shopt -s nullglob
tests=(scripts/tests/*_test.sh)
if [ "${#tests[@]}" -gt 0 ]; then bashunit "${tests[@]}"; fi
