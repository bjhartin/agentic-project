#!/usr/bin/env bash
# Checks for building-block-skill itself (bashunit; colored output): every building-block-* skill meets the standards.
# Run: ./checks.sh <trace_guid|none> [target ...]   (args or CHECK_TARGETS="skill-dir ..." scope; default: all building-block-* skill folders)
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
V=plugins/skill-authoring/skills/building-block-skill/scripts/verify-skill.sh
read -r -a dirs <<< "${CHECK_TARGETS:-}"
[ ${#dirs[@]} -gt 0 ] || mapfile -t dirs < <(ls -d plugins/*/skills/building-block-* 2>/dev/null)

# One test (one result line) per skill.
for d in "${dirs[@]}"; do
  eval "function test_skill_verifies_$(basename "$d" | tr -c 'A-Za-z0-9\n' _)() {
    local out; out=\$('$V' '$d' 2>&1); local rc=\$?
    assert_equals 0 \"\$rc\" \"\$(echo \"\$out\" | grep '^FAIL')\"
  }"
done

function test_log_script_records_the_run_lifecycle() {
  local B=plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh t
  t=$(mktemp -d); export BB_STATE_DIR=$t DD_API_KEY=
  local g; g=$($B start building-block-x "t" 2>/dev/null)
  $B verification-failed building-block-x "t" "$g" "a" >/dev/null 2>&1; $B verification-failed building-block-x "t" "$g" "b" >/dev/null 2>&1
  assert_equals 2 "$(cat "$t/bb-$g.attempts")" "each verification-failed increments attempt"
  $B finish building-block-x "t" "$g" ok >/dev/null 2>&1; assert_equals 2 "$?" "old ok status is rejected"
  $B finish building-block-x "t" "$g" finished >/dev/null 2>&1; assert_equals 0 "$?" "finished is accepted"
  $B verification-failed building-block-x "t" "$g" >/dev/null 2>&1; assert_equals 4 "$?" "nothing logs after finish"
  unset BB_STATE_DIR DD_API_KEY; rm -rf "$t"
}

function test_checks_require_a_trace_and_log_failures() {
  local C=plugins/building-blocks/skills/building-block-openapi-contract/checks.sh B=plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh t
  t=$(mktemp -d); export BB_STATE_DIR=$t DD_API_KEY=
  $C >/dev/null 2>&1; assert_equals 2 "$?" "checks.sh without a trace exits 2"
  printf 'openapi: 3.0.3\ninfo: {title: T, version: 1.0.0}\npaths: {/x: {get: {responses: {"200": {description: ok}}}}}\n' > "$t/bad.yaml"
  local g; g=$($B start building-block-openapi-contract "t" 2>/dev/null)
  $C "$g" "$t/bad.yaml" >/dev/null 2>&1; assert_equals 1 "$?" "a failing contract fails checks.sh"
  assert_equals 1 "$(cat "$t/bb-$g.attempts")" "the failed run logged verification-failed"
  $C none "$t/bad.yaml" >/dev/null 2>&1; assert_equals 1 "$(cat "$t/bb-$g.attempts")" "none logs nothing"
  unset BB_STATE_DIR DD_API_KEY; rm -rf "$t"
}

function test_log_script_rejects_bad_names() {
  plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh start not-a-bb-skill x >/dev/null 2>&1
  assert_equals 2 "$?"
}
