#!/usr/bin/env bash
# Quality gate for building-block-behavior-spec (bashunit; colored output). Tools: awk, yq, gitleaks.
# Run: ./checks.sh <trace_guid> [feature file or dir ...]   (default: every specs/features/<service>/*.feature)
# Structure is checked line-wise (Gherkin is line-oriented); the cucumber-scala codec and step definitions are checked with sbt.
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
FEATURES=specs/features
FILES=()

function set_up_before_script() {
  local t; read -r -a targets <<< "${CHECK_TARGETS:-$FEATURES}"
  for t in "${targets[@]}"; do
    if [ -d "$t" ]; then while IFS= read -r f; do FILES+=("$f"); done < <(find "$t" -name '*.feature' | sort)
    elif [ -f "$t" ]; then FILES+=("$t"); fi
  done
}

# Runs an awk program over every feature file; prints "file:line: problem" lines.
function each_file() { local f; for f in "${FILES[@]}"; do awk -v F="$f" "$1" "$f"; done; }

function test_there_are_feature_files() {
  assert_not_equals 0 "${#FILES[@]}" "Expected at least one .feature file under $FEATURES/<service>/"
}

function test_each_file_has_one_feature() {
  assert_equals "" "$(each_file '/^[[:space:]]*Feature:/ {n++} END {if (n != 1) print F ": expected exactly one Feature:, found " n+0}')" "One Feature: per file"
}

function test_each_scenario_has_one_when_followed_by_a_then() {
  assert_equals "" "$(each_file '
    function check() { if (name != "" && (w != 1 || t < 1)) print F ":" ln ": scenario needs exactly one When followed by at least one Then (" name ")" }
    /^[[:space:]]*(Scenario|Scenario Outline):/ { check(); name=$0; ln=FNR; w=0; t=0; next }
    /^[[:space:]]*When / { w++; next }
    /^[[:space:]]*Then / { if (w == 1) t++; next }
    END { check() }')" "Each scenario: Given (optional), one When, then Then"
}

function test_every_scenario_is_tagged_with_an_operation() {
  assert_equals "" "$(each_file '
    /^[[:space:]]*@/ { tags = tags " " $0; next }
    /^[[:space:]]*(Scenario|Scenario Outline):/ { if (tags !~ /@op:[A-Za-z][A-Za-z0-9]*/) print F ":" FNR ": scenario has no @op:<operationId> tag"; tags=""; next }
    /^[[:space:]]*($|#)/ { next }
    { tags="" }')" "Tag each scenario with @op:<operationId> on the line(s) directly above it"
}

function test_scenario_names_are_unique_within_a_feature() {
  assert_equals "" "$(each_file '
    /^[[:space:]]*(Scenario|Scenario Outline):/ { n=$0; sub(/^[[:space:]]*(Scenario Outline|Scenario):[[:space:]]*/, "", n); if (n in seen) print F ":" FNR ": duplicate scenario name: " n; seen[n]=1 }')" "Scenario names must be unique within a feature"
}

function test_steps_use_domain_language_not_http() {
  local pattern='(^|[^A-Za-z])(GET|POST|PUT|PATCH|DELETE)[[:space:]]|https?://|/[a-z]+/\{|\bHTTP\b|\bJSON\b|status( code)?[[:space:]]+[1-5][0-9][0-9]|(responds?|returns?)[[:space:]]+[1-5][0-9][0-9]\b'
  local bad="" f
  for f in "${FILES[@]}"; do
    bad="$bad$(grep -nE '^[[:space:]]*(Given|When|Then|And|But) ' "$f" | grep -E "$pattern" | sed "s|^|$f:|")"$'\n'
  done
  assert_equals "" "$(echo "$bad" | grep .)" "Steps state domain behavior: no HTTP verbs, URLs, JSON or status codes"
}

# The contract, once it exists, must agree with the spec in both directions. Before it exists the spec drives it, so these pass.
function contract_ops() { yq -r '.paths[][] | select(type == "!!map") | .operationId // ""' "contracts/openapi/$1.yaml" 2>/dev/null | grep . | sort -u; }
function spec_ops() { grep -ohE '@op:[A-Za-z][A-Za-z0-9]*' "$@" 2>/dev/null | sed 's/^@op://' | sort -u; }

function test_spec_and_contract_agree_on_operations() {
  local problems="" dir svc specified
  for dir in $(printf '%s\n' "${FILES[@]}" | xargs -n1 dirname | sort -u); do
    svc=$(basename "$dir")
    [ -f "contracts/openapi/$svc.yaml" ] || continue
    specified=$(spec_ops "$dir"/*.feature)
    problems="$problems$(comm -23 <(echo "$specified") <(contract_ops "$svc") | sed "s|^|$svc: tag @op:|; s|\$| names no contract operation;|")"$'\n'
    problems="$problems$(comm -13 <(echo "$specified") <(contract_ops "$svc") | sed "s|^|$svc: operation |; s|\$| has no scenario;|")"$'\n'
  done
  assert_equals "" "$(echo "$problems" | grep .)" "Every @op tag must be a contract operationId and every operationId needs a scenario"
}

function test_no_secrets_in_specs() {
  assert_equals 0 "$(gitleaks detect --no-git --source "$FEATURES" >/dev/null 2>&1; echo $?)" "gitleaks must find no secrets in $FEATURES/"
}

# Executable spec: templates installed unchanged, dependency declared, step definitions exist and compile, codec spec passes.
TPL=.github/plugins/building-blocks/skills/building-block-behavior-spec/templates
DEST=src/test/scala/com/bjhartin/testing/cucumber
STEPS=src/test/scala/com/bjhartin/specs

function test_cucumber_templates_are_installed_unchanged() {
  local bad="" f
  for f in CucumberCodec.scala CucumberCodecSpec.scala; do
    cmp -s "$TPL/$f" "$DEST/$f" || bad="$bad $DEST/$f differs from or is missing vs template;"
  done
  assert_equals "" "$bad" "Copy templates/CucumberCodec*.scala unchanged; add generators via Interpolator.create(extra)"
}

function test_cucumber_dependency_is_declared() {
  assert_equals 0 "$(grep -qE '"io.cucumber"[[:space:]]+%%[[:space:]]+"cucumber-scala"' build.sbt; echo $?)" "build.sbt must declare io.cucumber %% cucumber-scala in Test"
}

function test_step_definitions_exist() {
  assert_not_equals 0 "$(grep -rlE 'extends .*(ScalaDsl|EN)\b' "$STEPS" 2>/dev/null | wc -l)" "Expected a step definition class (extends ScalaDsl with EN) under $STEPS/"
}

function test_world_is_acquired_per_scenario_and_released() {
  local bad="" w
  for w in "$STEPS"/*World.scala; do
    [ -f "$w" ] || { bad="no *World.scala under $STEPS;"; break; }
    grep -qE 'def acquire[^=]*:[[:space:]]*IO\[' "$w" || bad="$bad $w lacks def acquire: IO[(World, IO[Unit])];"
  done
  grep -rqE 'After[[:space:]]*[({]' "$STEPS" 2>/dev/null || bad="$bad steps never release the world in an After hook;"
  assert_equals "" "$bad" "Each scenario acquires its own World (new steps instance) and releases it in an After hook; no global world"
}

function test_unit_tests_pass() {
  local out rc; out=$(SBT_TPOLECAT_CI=true sbt -batch test 2>&1); rc=$?
  assert_equals 0 "$rc" "sbt test (compile with tpolecat + WartRemover, then every unit test incl. CucumberCodecSpec) must pass; see: $(echo "$out" | grep -E 'error|FAILED' | head -5)"
}

# Features can only pass once the world is bound to the app (a *HttpWorld.scala exists); before that, steps are compiled, not run.
function test_feature_tests_pass_once_the_world_is_bound() {
  if ! ls "$STEPS"/*HttpWorld.scala >/dev/null 2>&1; then
    assert_equals 0 0 "world not bound yet (no *HttpWorld.scala); features are compiled by test_unit_tests_pass, not run"; return
  fi
  local out rc; out=$(SBT_TPOLECAT_CI=true sbt -batch 'Test/runMain io.cucumber.core.cli.Main --glue com.bjhartin.specs --plugin summary specs/features' 2>&1); rc=$?
  assert_equals 0 "$rc" "every scenario in specs/features must pass; see: $(echo "$out" | grep -E 'Failed|failed|error|Undefined|DecodingFailure' | head -5)"
}
