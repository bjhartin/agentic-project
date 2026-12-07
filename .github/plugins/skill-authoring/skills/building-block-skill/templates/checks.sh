#!/usr/bin/env bash
# The single deterministic quality gate for this building-block skill (bashunit; colored output).
# Run: ./checks.sh <trace_guid> [target ...]   (args or CHECK_TARGETS="path ..." scope it to what the skill just changed; default: whole scope)
# Add tests as functions named test_*. A test may call other scripts or tools; its exit code / assertions decide.
# Contract: exit 0 only if every test passes; no side effects.
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
read -r -a targets <<< "${CHECK_TARGETS:-}"

# function test_example() { assert_file_exists "some/file"; }
