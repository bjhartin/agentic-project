#!/usr/bin/env bash
# Unit-test a skill's checks.sh: every rule check must fail on a known-bad tree and pass on a known-good tree.
#   check-fixtures.sh <skill-dir>
# Layout under <skill-dir>/tests/:
#   good/                    minimal tree on which every rule check passes
#   bad/<test_name>/         overlay copied over good/; that one check must FAIL on the result
#   tool-delegated.txt       tests that only call a tool (sbt, scalafmt, gitleaks): "<test_name> <reason>", no bad fixture needed
# checks.sh honours CHECK_ROOT (the tree to check) and skips its build step when it is set.
# Prints PASS/FAIL lines; exit 1 on any FAIL. Needs bashunit (devcontainer).
dir=$(realpath "${1:?skill dir}"); checks="$dir/checks.sh"; t="$dir/tests"; fail=0
ok()  { echo "PASS $1"; }
bad() { echo "FAIL $1"; fail=1; }

[ -d "$t/good" ] || { bad "no tests/good tree: checks.sh has no fixture tests"; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# run_check <test_name> <tree>: exit status of bashunit running only that test against the tree
run_check() { CHECK_ROOT="$2" bashunit "$checks" --filter "$1" >"$tmp/out.log" 2>&1; }

for name in $(grep -oE '^(function +)?test_[A-Za-z0-9_]+' "$checks" | sed 's/^function *//' | sort -u); do
  if grep -qE "^$name( |$)" "$t/tool-delegated.txt" 2>/dev/null; then ok "$name: tool-delegated, no fixture needed"; continue; fi
  if [ ! -d "$t/bad/$name" ]; then bad "$name: no tests/bad/$name overlay (a check that is never seen failing proves nothing)"; continue; fi
  run_check "$name" "$t/good" && ok "$name passes on the good tree" || bad "$name fails on the good tree: $(sed 's/\x1b\[[0-9;]*m//g' "$tmp/out.log" | grep -iE 'fail|error' | head -2 | tr '\n' ' ')"
  rm -rf "$tmp/tree"; cp -r "$t/good" "$tmp/tree"; cp -r "$t/bad/$name/." "$tmp/tree/"
  run_check "$name" "$tmp/tree" && bad "$name still passes on the bad tree" || ok "$name fails on the bad tree"
done
for d in "$t"/bad/*/; do
  n=$(basename "$d"); grep -qE "^(function +)?$n\(" "$checks" || bad "tests/bad/$n has no matching test in checks.sh (stale fixture)"
done
exit $fail
