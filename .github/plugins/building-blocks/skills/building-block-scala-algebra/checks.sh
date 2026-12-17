#!/usr/bin/env bash
# Quality gate for building-block-scala-algebra (bashunit; colored output). Tools: sbt, scalafmt, yq, gitleaks.
# Run: ./checks.sh <trace_guid>
cd "${CHECK_ROOT:-$(git rev-parse --show-toplevel)}" || exit 1 # CHECK_ROOT: fixture tree, see scripts/check-fixtures.sh
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
SRC=src/main/scala/com/bjhartin
OUT=""; RC=0

# One sbt session serves compile and tests. tpolecat strict flags and WartRemover (no var/null/throw/return/casts) run as part of compile.
function set_up_before_script() { [[ -n "${CHECK_ROOT:-}" ]] && return 0; OUT=$(SBT_TPOLECAT_CI=true sbt -batch Test/compile test 2>&1); RC=$?; }

function test_compiles_with_strict_flags_and_warts() {
  assert_equals "" "$(echo "$OUT" | grep -E 'Compilation failed|\[error\]' | head -20)" "Algebras and interpreters must compile under tpolecat strict flags and WartRemover"
}

function test_service_tests_pass() {
  assert_equals 0 "$RC" "sbt Test/compile and test must pass; see: $(echo "$OUT" | grep -E 'FAILED|\*\*\*' | head -5)"
}

function test_every_contract_operation_has_an_algebra_method() {
  local missing="" op
  for op in $(yq -r '.paths[][] | select(type == "!!map") | .operationId // ""' contracts/openapi/*.yaml 2>/dev/null | grep .); do
    grep -rqE "def $op\(" "$SRC" || missing="$missing $op"
  done
  assert_equals "" "$missing" "Every contract operationId needs an algebra method of that name"
}

function test_algebras_are_traits_over_f_without_a_concrete_effect() {
  local traits; traits=$(grep -rlE '^trait [A-Za-z]+\[F\[_\]\]' "$SRC")
  assert_not_equals "" "$traits" "Expected at least one tagless-final trait X[F[_]]"
  # shellcheck disable=SC2086
  assert_equals "" "$(grep -nE '\bIO\b|IO\[|cats\.effect\.IO' $traits)" "Algebra files must not mention a concrete effect type (IO)"
}

function test_interpreters_are_polymorphic_in_f_with_monadthrow_or_stronger() {
  local bad="" f
  for f in $(grep -rlE '^object [A-Za-z]+Service' "$SRC"); do
    grep -qE 'def apply\[F\[_\]: *(MonadThrow|Async|Concurrent|Sync|Temporal|GenConcurrent|GenTemporal)' "$f" || bad="$bad $f"
  done
  assert_equals "" "$bad" "Service companions need apply[F[_]: MonadThrow (or stronger) ...]"
}

function test_errors_are_enums_and_methods_return_either() {
  assert_equals "" "$(grep -rnE '^\s+def [a-z][A-Za-z]*\(.*\): F\[' "$SRC" --include='*Service.scala' | grep -vE 'F\[Either\[[A-Za-z]+Error, ' | head)" "Service methods must return F[Either[<Service>Error, B]]"
  assert_not_equals "" "$(grep -rlE '^enum [A-Za-z]+Error' "$SRC")" "Expected an 'enum <Service>Error'"
}

function test_no_println_or_console_output() {
  assert_equals "" "$(grep -rnE '\b(println|print|printStackTrace)\(' "$SRC")" "Use cats-effect Console/logging, not println"
}

function test_sources_are_formatted() {
  assert_equals 0 "$(scalafmt --test --config .scalafmt.conf src >/dev/null 2>&1; echo $?)" "src must be scalafmt-clean"
}

function test_no_secrets_in_sources() {
  assert_equals 0 "$(gitleaks detect --no-git --source src >/dev/null 2>&1; echo $?)" "gitleaks must find no secrets in src/"
}

# The SKILL.md helper snippet is compiled (not just read) so it cannot rot when library versions change.
function test_skill_test_helper_snippet_compiles() {
  local dir=src/test/scala/skillsnippet; mkdir -p "$dir"
  awk '/^```scala$/{f=1;next} /^```$/{f=0} f' .github/plugins/building-blocks/skills/building-block-scala-algebra/SKILL.md | sed 's/^package .*/package skillsnippet/' > "$dir/PropertyIO.scala" # own package, so a project copy of PropertyIO does not clash
  local out; out=$(SBT_TPOLECAT_CI=true sbt -batch Test/compile 2>&1); local rc=$?
  rm -rf "$dir"
  assert_equals 0 "$rc" "The scala block in SKILL.md must compile as a test source: $(echo "$out" | grep -E '\[error\]' | head -5)"
}

function test_errors_carry_structure_not_lone_strings() {
  assert_equals "" "$(grep -rnE 'case [A-Za-z]+\([a-z]+: String\)' "$SRC" --include='*Error.scala')" "Error cases need structured data (e.g. Invalid(violations: NonEmptyList[Violation])), not a lone String"
}

function test_repositories_have_no_blind_save() {
  assert_equals "" "$(grep -rnE 'def (save|upsert|put)\(' "$SRC" --include='*Repository.scala')" "Use insert/update/remove with explicit semantics, not save/upsert/put"
}
