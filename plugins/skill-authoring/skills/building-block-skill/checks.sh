#!/usr/bin/env bash
# Checks for building-block-skill itself (bashunit; colored output): every building-block-* skill meets the standards.
# Run: ./checks.sh [target ...]   (args or CHECK_TARGETS="skill-dir ..." scope; default: all building-block-* skill folders)
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then CHECK_TARGETS="${CHECK_TARGETS:-$*}" exec bashunit "$0"; fi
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

function test_log_script_rejects_bad_names() {
  plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh start not-a-bb-skill x >/dev/null 2>&1
  assert_equals 2 "$?"
}
