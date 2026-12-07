#!/usr/bin/env bash
# Quality gate for building-block-scala-models (bashunit; colored output). Tools: sbt, scalafmt, gitleaks.
# Run: ./checks.sh <trace_guid>
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
GEN=target/scala-3.3.4/src_managed
OUT=""; RC=0

# One sbt session (slow to start) serves the compile and test checks: generate, compile, run the generated tests.
function set_up_before_script() { RC=0; OUT=$(sbt -batch Test/compile test 2>&1) || RC=$?; }

# bashunit swallows hook output, so the tail of sbt's output goes into the failing assertion messages instead of a bare "exit code 1".
function sbt_tail() { [[ $RC -ne 0 ]] && printf 'sbt exited %s; last 40 lines:\n%s' "$RC" "$(echo "$OUT" | tail -40)"; return 0; }

function test_generated_sources_compile() {
  assert_equals "" "$(echo "$OUT" | grep -E 'Compilation failed|\[error\]' | head -20)" "Generated models, codecs and Arbitraries must compile. $(sbt_tail)"
}

function test_generated_round_trip_tests_pass() {
  assert_equals 0 "$RC" "sbt Test/compile and test must pass (generated round-trip property tests included); see: $(echo "$OUT" | grep -E 'FAILED|\*\*\*' | head -5)"
}

# Gen.suchThat discards instead of retrying, so a Gen built with it silently yields nothing for some samples; generated Gens use retryUntil.
function test_generated_arbitraries_sample_every_time() {
  assert_equals "" "$(grep -rn 'suchThat' codegen $GEN 2>/dev/null | head -5)" "Generated Gens must use retryUntil, never suchThat"
  local specs; specs=$(grep -rl 'yields a value on every one of 1000 samples' $GEN 2>/dev/null)
  assert_not_equals "" "$specs" "Generated specs must sample every Arbitrary 1000 times"
  assert_equals "" "$(echo "$OUT" | grep -E 'Arbitrary yields a value.*\*\*\* FAILED' | head -5)" "Every generated Arbitrary must yield a value on all 1000 samples"
}

function test_generated_sources_are_formatted() {
  local files; files=$(find $GEN -name '*.scala' 2>/dev/null)
  assert_not_equals "" "$files" "No generated sources found; did generation run?"
  # shellcheck disable=SC2086
  assert_equals 0 "$(scalafmt --test --config .scalafmt.conf $files >/dev/null 2>&1; echo $?)" "Generated sources must be scalafmt-clean (generatedSources formats them)"
}

function test_nothing_generated_is_committed() {
  assert_equals "" "$(git ls-files src | xargs -r grep -l '^// GENERATED from the OpenAPI')" "Generated sources must never be committed"
}

function test_no_secrets_in_templates() {
  assert_equals 0 "$(gitleaks detect --no-git --source codegen >/dev/null 2>&1; echo $?)" "gitleaks must find no secrets in codegen/"
}

# Compile and tests cover the rest (missing Validator given, Arbitraries that violate a validator). This only checks each validator has its own test.
function test_every_validated_schema_has_a_validator_spec() {
  local missing="" name
  for name in $(yq -r '.components.schemas | to_entries[] | select(.value."x-scala-validated" == true) | .key' contracts/openapi/*.y*ml 2>/dev/null); do
    find src/test -name "${name}ValidatorSpec.scala" | grep -q . || missing="$missing $name"
  done
  assert_equals "" "$missing" "Each x-scala-validated schema needs a <Schema>ValidatorSpec in src/test"
}
