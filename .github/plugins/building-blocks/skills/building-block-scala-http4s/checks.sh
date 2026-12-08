#!/usr/bin/env bash
# Quality gate for building-block-scala-http4s (bashunit; colored output). Tools: sbt, yq, curl, gitleaks.
# Run: ./checks.sh <trace_guid> [service ...]   (default: every src/main/scala/com/bjhartin/<service>/http directory)
# Operations are tied to the contract by `// @op:<operationId>` markers in the routes and `[<operationId>]` in test names.
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
SRC=src/main/scala/com/bjhartin
TST=src/test/scala/com/bjhartin
SERVICES=()

function set_up_before_script() {
  local s; read -r -a targets <<< "${CHECK_TARGETS:-}"
  if [ "${#targets[@]}" -gt 0 ]; then SERVICES=("${targets[@]}")
  else for s in "$SRC"/*/http; do [ -d "$s" ] && SERVICES+=("$(basename "$(dirname "$s")")"); done; fi
}

function contract_ops() { yq -r '.paths[][] | select(type == "!!map") | .operationId // ""' "contracts/openapi/$1.yaml" 2>/dev/null | grep . | sort -u; }
function declared_codes() { yq -r '.paths[][] | select(type == "!!map") | .responses | keys | .[]' "contracts/openapi/$1.yaml" 2>/dev/null | grep -E '^[1-4]' | sort -u; }
function produced_codes() {
  grep -ohE '(^|[^.A-Za-z])(Ok|Created|NoContent|BadRequest|Unauthorized|Forbidden|NotFound|Conflict|UnprocessableEntity)\(' "$SRC/$1"/http/*.scala 2>/dev/null |
    sed -E 's/^[^A-Za-z]?//; s/\($//' |
    sed 's/^Ok$/200/; s/^Created$/201/; s/^NoContent$/204/; s/^BadRequest$/400/; s/^Unauthorized$/401/; s/^Forbidden$/403/; s/^NotFound$/404/; s/^Conflict$/409/; s/^UnprocessableEntity$/422/' | sort -u
}

# Runs "$1 <service>" for each service; collects any output as problems.
function each_service() { local s out=""; for s in "${SERVICES[@]}"; do out="$out$("$1" "$s")"$'\n'; done; echo "$out" | grep .; }

function test_there_is_a_service_with_http_code() {
  assert_not_equals 0 "${#SERVICES[@]}" "Expected $SRC/<service>/http/ (routes and an IOApp) for a service with contracts/openapi/<service>.yaml"
}

function ops_vs_routes() {
  local s=$1 routed; routed=$(grep -ohE '@op:[A-Za-z][A-Za-z0-9]*' "$SRC/$s"/http/*Routes.scala 2>/dev/null | sed 's/^@op://' | sort -u)
  comm -23 <(echo "$routed") <(contract_ops "$s") | sed "s|^|$s: route marker @op:|; s|\$| names no contract operation;|"
  comm -13 <(echo "$routed") <(contract_ops "$s") | sed "s|^|$s: operation |; s|\$| has no route (// @op:<id> above its case);|"
}
function test_every_contract_operation_has_a_route() {
  assert_equals "" "$(each_service ops_vs_routes)" "Routes and the contract must agree on operations, both ways"
}

function ops_vs_tests() {
  local s=$1 op; for op in $(contract_ops "$s"); do
    grep -qF "[$op]" "$TST/$s"/http/*Spec.scala 2>/dev/null || echo "$s: no test named [$op];"
  done
}
function test_every_operation_has_a_routes_test() {
  assert_equals "" "$(each_service ops_vs_tests)" "Each operation needs a test whose name contains [operationId] under $TST/<service>/http/"
}

function codes_vs_contract() {
  local s=$1
  comm -23 <(produced_codes "$s") <(declared_codes "$s") | sed "s|^|$s: routes produce |; s|\$| but the contract declares no such response (change the contract first);|"
  comm -13 <(produced_codes "$s") <(declared_codes "$s") | sed "s|^|$s: contract declares |; s|\$| but no route code produces it;|"
}
function test_statuses_match_the_contract() {
  assert_equals "" "$(each_service codes_vs_contract)" "Statuses the routes produce (below 5xx) and the contract's declared responses must agree, both ways"
}

function version_header() {
  local s=$1
  if grep -q 'endpoint_version' "contracts/openapi/$s.yaml" 2>/dev/null && ! { grep -q 'endpoint_version' "$SRC/$s"/http/*Routes.scala && grep -q 'putHeaders' "$SRC/$s"/http/*Routes.scala; }; then echo "$s: contract declares endpoint_version but the routes never set it;"; fi
}
function test_declared_response_headers_are_set() {
  assert_equals "" "$(each_service version_header)" "Response headers the contract declares must be set by the routes"
}

function test_there_is_a_runnable_app_per_service() {
  local s bad=""; for s in "${SERVICES[@]}"; do grep -qE 'object [A-Za-z]+ extends IOApp' "$SRC/$s"/http/*.scala 2>/dev/null || bad="$bad $s: no IOApp object;"; done
  assert_equals "" "$bad" "Each service needs an IOApp object under $SRC/<service>/http/"
}

function test_routes_compile_with_strict_flags_and_their_tests_pass() {
  local out rc; out=$(SBT_TPOLECAT_CI=true sbt -batch 'Test/compile' 'testOnly *RoutesSpec' 2>&1); rc=$?
  assert_equals 0 "$rc" "sbt Test/compile (tpolecat + WartRemover) and *RoutesSpec must pass; see: $(echo "$out" | grep -E 'error|FAILED|\*\*\*' | head -5)"
}

# Starts the real app on a free port and calls it over HTTP: the server must come up and route a GET with an unknown id to a declared response.
function smoke() {
  local s=$1 main port log pid code i path
  main=$(grep -lE 'object [A-Za-z]+ extends IOApp' "$SRC/$s"/http/*.scala | head -1)
  main="com.bjhartin.$s.http.$(basename "$main" .scala)"
  port=$((20000 + RANDOM % 20000)); log=$(mktemp)
  PORT=$port SBT_TPOLECAT_CI=true setsid sbt -batch "runMain $main" > "$log" 2>&1 & pid=$!
  for i in $(seq 1 90); do curl -s -o /dev/null --max-time 2 "http://127.0.0.1:$port/" && break; sleep 2; done
  path=$(yq -r '.paths | to_entries[] | select(.value.get != null and (.key | test("\{"))) | .key' "contracts/openapi/$s.yaml" | head -1 | sed -E 's/\{[^}]+\}/00000000-0000-0000-0000-000000000000/g')
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 -H 'endpoint_version: 1' "http://127.0.0.1:$port$path")
  kill -TERM -- "-$pid" 2>/dev/null
  if [ "$code" != "404" ]; then echo "$s: GET $path on the running app returned '$code', expected 404 (log: $(grep -E 'error|Exception' "$log" | head -3));"; fi
  rm -f "$log"
}
function test_the_app_runs_locally_and_answers() {
  assert_equals "" "$(each_service smoke)" "The app must start and answer over HTTP"
}

function test_a_request_without_endpoint_version_is_served() {
  local s bad=""; for s in "${SERVICES[@]}"; do grep -q 'without endpoint_version' "$TST/$s"/http/*Spec.scala 2>/dev/null || bad="$bad $s: no routes test named 'without endpoint_version' (no header means the default version);"; done
  assert_equals "" "$bad" "A request without endpoint_version must be served with the default version, never rejected"
}

# The behavior spec runs against the real app over HTTP (the world binding), not only compiled.
function test_cucumber_features_pass_against_the_app() {
  local out rc; out=$(SBT_TPOLECAT_CI=true sbt -batch 'Test/runMain io.cucumber.core.cli.Main --glue com.bjhartin.specs --plugin summary specs/features' 2>&1); rc=$?
  assert_equals 0 "$rc" "cucumber features must pass against the running app; see: $(echo "$out" | grep -E 'Failed|failed|error|Undefined|No OrdersWorld' | head -5)"
}

function test_no_secrets_in_http_code() {
  assert_equals 0 "$(gitleaks detect --no-git --source "$SRC" >/dev/null 2>&1; echo $?)" "gitleaks must find no secrets in $SRC/"
}
