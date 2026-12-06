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

function test_log_script_rejects_bad_names() {
  plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh start not-a-bb-skill x >/dev/null 2>&1
  assert_equals 2 "$?"
}
