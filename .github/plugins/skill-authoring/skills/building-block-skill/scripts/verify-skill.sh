#!/usr/bin/env bash
# Verify a building-block skill folder meets the repo standards. Usage: verify-skill.sh <skill-dir>
# Areas: structure, logging, checks.sh presence/non-emptiness, checks.sh integration.
set -u
dir=${1:?skill dir}; name=$(basename "$dir"); skill="$dir/SKILL.md"; checks="$dir/checks.sh"; fail=0
ok()  { echo "PASS $1"; }
bad() { echo "FAIL $1"; fail=1; }
line_of() { grep -nE "$1" "$skill" 2>/dev/null | head -1 | cut -d: -f1; }

# structure
case "$name" in building-block-*) ok "name prefix";; *) bad "name must start with building-block-";; esac
[ -s "$skill" ] && ok "SKILL.md exists and is non-empty" || bad "SKILL.md missing or empty"
grep -q "^name: $name\$" "$skill" 2>/dev/null && ok "frontmatter name matches folder" || bad "frontmatter name must equal folder name"
grep -qi create "$skill" 2>/dev/null && grep -qi modify "$skill" && grep -qi delete "$skill" && ok "create/modify/delete trigger" || bad "SKILL.md must mention create, modify and delete"
[ -s "$dir/CHANGELOG.md" ] && ok "CHANGELOG.md non-empty" || bad "CHANGELOG.md missing or empty"
[ -s "evals/$name/cases.md" ] && ok "evals cases non-empty" || bad "evals/$name/cases.md missing or empty"

# logging
start=$(line_of 'bb-log.sh start|\$BB start'); finish=$(line_of 'bb-log.sh finish|\$BB finish')
[ -n "$start" ] && ok "start log step" || bad "missing bb-log start step"
[ -n "$finish" ] && ok "finish log step" || bad "missing bb-log finish step"
[ -n "$start" ] && [ -n "$finish" ] && [ "$start" -lt "$finish" ] && ok "start precedes finish" || bad "start log must come before finish log"
grep -qE '\$trace|"\$trace"' "$skill" 2>/dev/null && ok "trace_guid carried to finish" || bad "finish must reuse the \$trace from start"
grep -qE '(finish|\$BB finish).*finished' "$skill" 2>/dev/null && grep -qE '(finish|\$BB finish).*failed' "$skill" && ok "finish reports finished|failed" || bad "finish must pass finished|failed"
grep -qE 'checks\.sh +"?\$trace' "$skill" 2>/dev/null && ok "SKILL.md passes \$trace to checks.sh" || bad "SKILL.md must run checks.sh with \"$trace\" so failed runs are logged"
grep -q 'run-checks.sh' "$checks" 2>/dev/null && ok "checks.sh launches via run-checks.sh" || bad "checks.sh must launch through scripts/run-checks.sh (logs verification-failed)"

# retrospective: last step, after the finish log, points at the shared criteria
retro=$(grep -nE 'retrospective\.md' "$skill" 2>/dev/null | tail -1 | cut -d: -f1)
[ -n "$retro" ] && ok "retrospective step references retrospective.md" || bad "SKILL.md must end with a retrospective step pointing to building-block-skill/retrospective.md"
[ -n "$retro" ] && [ -n "$finish" ] && [ "$retro" -gt "$finish" ] && ok "retrospective comes after the finish log" || bad "retrospective step must come after the finish log (it is not part of the measured run)"
grep -q 'bb-propose\.sh' "$skill" 2>/dev/null && ok "retrospective files proposals via bb-propose.sh" || bad "retrospective step must file proposals with bb-propose.sh (never wait for the user)"

# run discipline: start log first, separate commands, real trace, required retrospective line
grep -qi 'first tool call' "$skill" 2>/dev/null && ok "run discipline: start log is the first tool call" || bad "SKILL.md must say the start log is the very first tool call (run-discipline paragraph)"
grep -qi 'separate commands' "$skill" 2>/dev/null && ok "run discipline: start, checks, finish are separate commands" || bad "SKILL.md must say start, checks and finish are separate commands"
grep -qiE 'never run `?checks\.sh`? without a real' "$skill" 2>/dev/null && ok "run discipline: never checks without a real trace" || bad "SKILL.md must say never run checks.sh without a real \"\$trace\""
grep -qiE 'retrospective \(required' "$skill" 2>/dev/null && ok "retrospective marked required" || bad "retrospective step must be marked required (a run without it is incomplete)"
grep -qE 'final message.*`Retrospective:`|line starting `Retrospective:`' "$skill" 2>/dev/null && ok "final message ends with a Retrospective: line" || bad "SKILL.md must say the final message ends with a line starting \`Retrospective:\`"

# diagram: every block is a node in docs/building-blocks.md with a click link to its doc and at least one arrow (the meta skill is not a block)
DIAGRAM=${DIAGRAM_DOC:-docs/building-blocks.md}; short=${name#building-block-}
if [ "$name" != building-block-skill ]; then
  id=$(grep -oE "^ *[A-Za-z0-9_]+\[\"$short\"\]" "$DIAGRAM" 2>/dev/null | head -1 | sed -E 's/^ *([A-Za-z0-9_]+)\[.*/\1/')
  [ -n "$id" ] && ok "diagram node for $short" || bad "docs/building-blocks.md needs a node labelled \"$short\" (standard 11)"
  href=$(grep -oE "^ *click ${id:-__none__} href \"[^\"]+\"" "$DIAGRAM" 2>/dev/null | head -1 | sed -E 's/.*href "([^"]+)"/\1/')
  [ "$href" = "building-blocks/$short.md" ] && [ -f "$(dirname "$DIAGRAM")/$href" ] && ok "diagram click link resolves to a block doc" || bad "docs/building-blocks.md needs 'click ${id:-<id>} href \"building-blocks/$short.md\"' pointing at an existing doc"
  [ -n "$id" ] && grep -qE "^ *(${id} +--> +[A-Za-z0-9_]+|[A-Za-z0-9_]+ +--> +${id})\$" "$DIAGRAM" && ok "diagram has a dependency arrow for $short" || bad "docs/building-blocks.md needs at least one dependency arrow to or from \"$short\""
fi

# checks.sh presence and non-emptiness
[ -f "$checks" ] && ok "checks.sh exists" || bad "checks.sh missing (one entry script next to SKILL.md)"
[ -s "$checks" ] && ok "checks.sh non-empty" || bad "checks.sh empty"
[ -x "$checks" ] && ok "checks.sh executable" || bad "checks.sh not executable"
n=$(grep -cE "^(function +)?test_[A-Za-z0-9_]+\(\)|^for .*test_|eval \"function test_" "$checks" 2>/dev/null || echo 0)
[ "${n:-0}" -ge 1 ] && ok "checks.sh defines $n test_* function(s)" || bad "checks.sh defines no test_* function (commented-out examples do not count)"
grep -q 'bashunit' "$checks" 2>/dev/null && ok "checks.sh uses bashunit" || bad "checks.sh must use bashunit (colored, consistent output)"
# every test_ function must have a non-empty body
empty=$(awk '/^(function +)?test_[A-Za-z0-9_]+\(\) *\{ *\}/{print $1}' "$checks" 2>/dev/null)
[ -z "$empty" ] && ok "no empty test bodies" || bad "empty test bodies: $empty"

# checks.sh integration
cl=$(line_of 'checks\.sh')
[ -n "$cl" ] && ok "SKILL.md references checks.sh" || bad "SKILL.md must run checks.sh"
[ -n "$cl" ] && [ -n "$finish" ] && [ "$cl" -lt "$finish" ] && ok "checks.sh runs before finish log" || bad "checks.sh must run before the finish log"
grep -qiE 'until it passes|re-run|rerun' "$skill" 2>/dev/null && ok "loop: fix and re-run until pass" || bad "SKILL.md must say to fix failures and re-run checks.sh until it passes"
extra=$(find "$dir" -maxdepth 2 -name '*checks*' ! -name checks.sh ! -name run-checks.sh ! -path '*/templates/*' 2>/dev/null)
[ -z "$extra" ] && ok "single checks entry point" || bad "extra checks entry scripts found (only checks.sh is the entry point): $extra"

# fixture tests: every rule check in checks.sh must be seen failing on known-bad input (scripts/check-fixtures.sh)
GRANDFATHERED="building-block-behavior-spec building-block-openapi-contract building-block-scala-models building-block-scala-http4s building-block-skill"
if [ -d "$dir/tests/good" ]; then
  fx=$("$(dirname "$0")/check-fixtures.sh" "$dir" 2>&1) && ok "checks.sh fixture tests: each rule check fails on its bad fixture" \
    || { bad "checks.sh fixture tests failed"; echo "$fx" | grep '^FAIL' | sed 's/^/  /'; }
elif [[ " $GRANDFATHERED " == *" $name "* ]]; then
  ok "checks.sh fixture tests: grandfathered (add tests/ the next time its checks change)"
else
  bad "checks.sh needs fixture tests: tests/good, tests/bad/<test_name>/ per rule check (see scripts/check-fixtures.sh)"
fi
exit $fail
