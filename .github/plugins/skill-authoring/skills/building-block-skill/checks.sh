#!/usr/bin/env bash
# Checks for building-block-skill itself (bashunit; colored output): every building-block-* skill meets the standards.
# Run: ./checks.sh <trace_guid> [target ...]   (args or CHECK_TARGETS="skill-dir ..." scope; default: all building-block-* skill folders)
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
V=.github/plugins/skill-authoring/skills/building-block-skill/scripts/verify-skill.sh
read -r -a dirs <<< "${CHECK_TARGETS:-}"
[ ${#dirs[@]} -gt 0 ] || mapfile -t dirs < <(ls -d .github/plugins/*/skills/building-block-* 2>/dev/null)

# One test (one result line) per skill.
for d in "${dirs[@]}"; do
  eval "function test_skill_verifies_$(basename "$d" | tr -c 'A-Za-z0-9\n' _)() {
    local out; out=\$('$V' '$d' 2>&1); local rc=\$?
    assert_equals 0 \"\$rc\" \"\$(echo \"\$out\" | grep '^FAIL')\"
  }"
done

function test_log_script_records_the_run_lifecycle() {
  local B=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh t
  t=$(mktemp -d); export BB_STATE_DIR=$t DD_API_KEY=
  local g; g=$($B start building-block-x "t" 2>/dev/null)
  $B verification-failed building-block-x "t" "$g" "a" >/dev/null 2>&1; $B verification-failed building-block-x "t" "$g" "b" >/dev/null 2>&1
  assert_equals 2 "$(cat "$t/bb-$g.attempts")" "each verification-failed increments attempt"
  $B finish building-block-x "t" "$g" ok >/dev/null 2>&1; assert_equals 2 "$?" "old ok status is rejected"
  $B finish building-block-x "t" "$g" finished >/dev/null 2>&1; assert_equals 0 "$?" "finished is accepted"
  $B verification-failed building-block-x "t" "$g" >/dev/null 2>&1; assert_equals 4 "$?" "nothing logs after finish"
  unset BB_STATE_DIR DD_API_KEY; rm -rf "$t"
}

function test_log_delivery_retries_transient_failures() {
  local B=$PWD/.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh t
  t=$(mktemp -d); mkdir "$t/bin"
  # fake curl: prints 000 for the first $FAILS calls, then 202; counts calls
  printf '#!/usr/bin/env bash\nn=$(cat "$BB_STATE_DIR/n" 2>/dev/null || echo 0); echo $((n+1)) > "$BB_STATE_DIR/n"\n[ "$n" -lt "$FAILS" ] && printf 000 || printf 202\n' > "$t/bin/curl"; chmod +x "$t/bin/curl"
  local env=(env PATH="$t/bin:$PATH" BB_STATE_DIR="$t" DD_API_KEY=k BB_RETRY_DELAY=0 BB_E_TRACE=g BB_E_VERB=Finished BB_E_TASK=t BB_E_SKILL=building-block-x BB_E_STATUS=finished BB_E_EXTRA= BB_E_ATTEMPT= BB_E_ELAPSED=1 BB_E_LOOPS=0 BB_E_NOW=1)
  "${env[@]}" FAILS=2 "$B" __emit >/dev/null 2>&1
  assert_equals 3 "$(cat "$t/n")" "retried until the intake accepted it"
  assert_file_not_exists "$t/bb-log.errors"
  rm "$t/n"; "${env[@]}" FAILS=99 "$B" __emit >/dev/null 2>&1
  assert_equals 4 "$(cat "$t/n")" "gives up after 4 attempts"
  assert_equals 1 "$(wc -l < "$t/bb-log.errors")" "one error entry after the last attempt"
  rm -rf "$t"
}

function test_checks_require_a_trace_and_log_failures() {
  local C=.github/plugins/building-blocks/skills/building-block-openapi-contract/checks.sh B=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh t
  t=$(mktemp -d); export BB_STATE_DIR=$t DD_API_KEY=
  $C >/dev/null 2>&1; assert_equals 2 "$?" "checks.sh without a trace exits 2"
  printf 'openapi: 3.0.3\ninfo: {title: T, version: 1.0.0}\npaths: {/x: {get: {responses: {"200": {description: ok}}}}}\n' > "$t/bad.yaml"
  local g; g=$($B start building-block-openapi-contract "t" 2>/dev/null)
  $C "$g" "$t/bad.yaml" >/dev/null 2>&1; assert_equals 1 "$?" "a failing contract fails checks.sh"
  assert_equals 1 "$(cat "$t/bb-$g.attempts")" "the failed run logged verification-failed"
  unset BB_STATE_DIR DD_API_KEY; rm -rf "$t"
}

function test_propose_files_comments_and_never_blocks() {
  local P=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-propose.sh t out
  t=$(mktemp -d); export GH_TOKEN=x BB_ISSUES_REPO=o/r STUB_LOG=$t/calls
  printf '#!/usr/bin/env bash\necho "$@" >> "$STUB_LOG"\ncase "$1 $2" in "issue list") echo "${STUB_LIST:-[]}";; "issue create") echo https://x/issues/9;; esac\n[ -z "${STUB_FAIL:-}" ]\n' > "$t/gh"; chmod +x "$t/gh"
  out=$(echo body | PATH="$t:$PATH" $P file building-block-x g1 "Do it faster")
  assert_equals "filed https://x/issues/9" "$out" "new issue is filed"
  assert_equals 1 "$(grep -c -- '--repo o/r.*--label skill:building-block-x' "$t/calls")" "issue goes to the owning repo with the skill label"
  out=$(echo body | STUB_LIST='[{"number":4,"title":"do IT faster"}]' PATH="$t:$PATH" $P file building-block-x g1 "Do it faster")
  assert_equals "commented #4 (same title already open)" "$out" "same open title gets a comment"
  out=$(echo body | STUB_FAIL=1 PATH="$t:$PATH" $P file building-block-x g1 "T"); local rc=$?
  assert_equals 0 "$rc" "gh failure does not fail the run"
  assert_equals "NOT FILED" "$(echo "$out" | head -1 | cut -c1-9)" "gh failure prints the proposal"
  echo b | PATH="$t:$PATH" $P file other g1 T >/dev/null 2>&1; assert_equals 2 "$?" "bad skill name is rejected"
  unset GH_TOKEN BB_ISSUES_REPO STUB_LOG; rm -rf "$t"
}

function test_check_fixtures_flags_missing_and_vacuous_bad_fixtures() {
  local F=.github/plugins/skill-authoring/skills/building-block-skill/scripts/check-fixtures.sh
  local A=.github/plugins/building-blocks/skills/building-block-scala-algebra t out
  t=$(mktemp -d); cp -r "$A" "$t/skill"
  "$F" "$t/skill" >/dev/null 2>&1; assert_equals 0 "$?" "intact fixtures pass"
  cp "$t/skill/tests/good/src/main/scala/com/bjhartin/orders/OrderRepository.scala" "$t/skill/tests/bad/test_repositories_have_no_blind_save/src/main/scala/com/bjhartin/orders/"
  rm -rf "$t/skill/tests/bad/test_no_println_or_console_output"
  out=$("$F" "$t/skill" 2>&1); assert_equals 1 "$?" "bad fixtures that do not break their check fail the run"
  assert_equals 1 "$(echo "$out" | grep -c 'test_repositories_have_no_blind_save still passes on the bad tree')" "vacuous bad fixture is named"
  assert_equals 1 "$(echo "$out" | grep -c 'test_no_println_or_console_output: no tests/bad')" "check without a bad fixture is named"
  rm -rf "$t"
}

function test_diagram_requires_node_link_and_arrow() {
  local V=.github/plugins/skill-authoring/skills/building-block-skill/scripts/verify-skill.sh S=.github/plugins/building-blocks/skills/building-block-scala-models t out
  t=$(mktemp -d); mkdir "$t/building-blocks"; touch "$t/building-blocks/scala-models.md"
  printf 'flowchart LR\n  models["scala-models"]\n  contract["openapi-contract"]\n\n  contract --> models\n  click models href "building-blocks/scala-models.md"\n' > "$t/good.md"
  out=$(DIAGRAM_DOC=$t/good.md $V $S 2>&1 | grep -E 'diagram|FAIL.*building-blocks.md'); assert_equals 0 "$(echo "$out" | grep -c '^FAIL')" "complete diagram entry passes"
  printf 'flowchart LR\n  contract["openapi-contract"]\n' > "$t/nonode.md"
  assert_equals 1 "$(DIAGRAM_DOC=$t/nonode.md $V $S 2>&1 | grep -c '^FAIL.*node labelled "scala-models"')" "missing node is flagged"
  sed '/click/d' "$t/good.md" > "$t/nolink.md"
  assert_equals 1 "$(DIAGRAM_DOC=$t/nolink.md $V $S 2>&1 | grep -c '^FAIL.*click models')" "missing click link is flagged"
  sed 's/^  click.*/  click models href "building-blocks\/gone.md"/' "$t/good.md" > "$t/baddoc.md"
  assert_equals 1 "$(DIAGRAM_DOC=$t/baddoc.md $V $S 2>&1 | grep -c '^FAIL.*click models')" "link to a missing doc is flagged"
  sed '/-->/d' "$t/good.md" > "$t/noarrow.md"
  assert_equals 1 "$(DIAGRAM_DOC=$t/noarrow.md $V $S 2>&1 | grep -c '^FAIL.*dependency arrow')" "node with no arrow is flagged"
  rm -rf "$t"
}

function test_log_script_rejects_bad_names() {
  .github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh start not-a-bb-skill x >/dev/null 2>&1
  assert_equals 2 "$?"
}
