#!/usr/bin/env bash
# Quality gate for building-block-scala-models (bashunit; colored output). Tools: sbt, scalafmt, yq, jq, gitleaks.
# Run: ./checks.sh <trace_guid> [target ...]   (targets = contract files for the typing lint; default: contracts/openapi/*.y*ml)
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
read -r -a targets <<< "${CHECK_TARGETS:-}"
[ ${#targets[@]} -gt 0 ] || mapfile -t targets < <(ls contracts/openapi/*.y*ml 2>/dev/null)
GEN=target/scala-3.3.4/src_managed
OUT=""; RC=0

# One sbt session (slow to start) serves the compile and test checks: generate, compile, run the generated tests.
function set_up_before_script() { OUT=$(sbt -batch Test/compile test 2>&1); RC=$?; }

function test_generated_sources_compile() {
  assert_equals "" "$(echo "$OUT" | grep -E 'Compilation failed|\[error\]' | head -20)" "Generated models, codecs and Arbitraries must compile"
}

function test_generated_round_trip_tests_pass() {
  assert_equals 0 "$RC" "sbt Test/compile and test must pass (generated round-trip property tests included); see: $(echo "$OUT" | grep -E 'FAILED|\*\*\*' | head -5)"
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

# Typing lives in the templates (format -> type); a plain string id would silently stay a String, so the contract must say uuid.
function test_ids_are_uuids() {
  local f errs=""
  for f in "${targets[@]}"; do
    errs+=$(yq -o=json "$f" | jq -r --arg f "$f" '
      def idlike: test("^id$|Id$|_id$");
      ( [.. | objects | select(has("properties")) | .properties | to_entries[]
          | select(.key | idlike) | select(.value.type == "string" and (.value.format // "") != "uuid") | "\($f): field \(.key)"]
      + [.. | objects | select(has("name") and has("in") and has("schema"))
          | select(.name | idlike) | select(.schema.type == "string" and (.schema.format // "") != "uuid") | "\($f): parameter \(.name)"]
      ) | unique[]')$'\n'
  done
  assert_equals "" "$(echo "$errs" | sed '/^$/d')" "Id fields and parameters must be type: string, format: uuid"
}

function test_no_secrets_in_templates() {
  assert_equals 0 "$(gitleaks detect --no-git --source codegen >/dev/null 2>&1; echo $?)" "gitleaks must find no secrets in codegen/"
}
