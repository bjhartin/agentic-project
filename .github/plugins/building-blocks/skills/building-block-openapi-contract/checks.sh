#!/usr/bin/env bash
# Quality gate for building-block-openapi-contract (bashunit; colored output). Tools: redocly, yq, jq.
# Run: ./checks.sh <trace_guid> [target ...]   (args or CHECK_TARGETS="file ..." scope; default: contracts/openapi/*.y*ml)
cd "$(git rev-parse --show-toplevel)" || exit 1
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
read -r -a targets <<< "${CHECK_TARGETS:-}"
[ ${#targets[@]} -gt 0 ] || mapfile -t targets < <(ls contracts/openapi/*.y*ml 2>/dev/null)

VERSION_RE='^[1-9][0-9]*$' # endpoint versions are positive integer majors, starting at 1
# $ref-aware: shared components stay shared (no need to inline). r resolves a $ref against the document root.
PRELUDE='. as $root | def r: if type == "object" and has("$ref")
  then (."$ref" | ltrimstr("#/") | split("/") | map(gsub("~1"; "/") | gsub("~0"; "~"))) as $p | ($root | getpath($p)) | r
  else . end;'
OPS='$root.paths | to_entries[] | .key as $p | .value as $item | $item | to_entries[]
     | select(.key | test("^(get|put|post|delete|patch|head|options|trace)$"))
     | {id: "\($p) \(.key | ascii_upcase)",
        op: (.value | .parameters = ((($item.parameters // []) + (.parameters // [])) | map(r))
             | .responses = ((.responses // {}) | map_values(r | .headers = ((.headers // {}) | map_values(r)))))}'
WORK_DIR=""

function set_up_before_script() {
  WORK_DIR=$(mktemp -d)
  local f
  for f in "${targets[@]}"; do
    redocly bundle "$f" -o "$WORK_DIR/$(basename "$f").json" >/dev/null 2>"$WORK_DIR/$(basename "$f").err" || true
  done
}

function tear_down_after_script() { rm -rf "$WORK_DIR"; }

# Prints "<file>: <offender>" for every line a jq filter emits against each contract (bundled, $refs intact).
function offenders() {
  local f j
  for f in "${targets[@]}"; do
    j="$WORK_DIR/$(basename "$f").json"
    if [ ! -s "$j" ]; then echo "$f: could not bundle: $(cat "$WORK_DIR/$(basename "$f").err")"; continue; fi
    jq -r "$PRELUDE $1" "$j" 2>&1 | sed "s|^|$f: |"
  done
}

function test_there_are_contracts_to_check() {
  assert_not_equals 0 "${#targets[@]}"
}

function test_contracts_validate_with_openapi_tooling() {
  local f out errs=""
  for f in "${targets[@]}"; do
    out=$(redocly lint --config "$(dirname "${BASH_SOURCE[0]}")/redocly.yaml" "$f" 2>&1) || errs+="$f failed validation:
$out
"
  done
  assert_equals "" "$errs" "Contract must validate with OpenAPI tooling (redocly lint)"
}

function test_operations_have_descriptions() {
  assert_equals "" "$(offenders "$OPS | select((.op.description // \"\") == \"\") | .id")" "Every operation needs a description"
}

function test_parameters_have_descriptions() {
  assert_equals "" "$(offenders "$OPS | .id as \$i | .op.parameters[]? | select((.description // \"\") == \"\") | \"\\(\$i) param \\(.name)\"")" "Every parameter needs a description"
}

function test_models_have_descriptions() {
  assert_equals "" "$(offenders '.components.schemas // {} | to_entries[] | select((.value.description // "") == "") | .key')" "Every model (component schema) needs a description"
}

function test_fields_have_descriptions() {
  assert_equals "" "$(offenders '[.. | objects | select(has("properties")) | .properties | to_entries[]
    | select((.value | r | .description // "") == "") | .key] | unique[]')" "Every field needs a description"
}

function test_operations_request_endpoint_version_header() {
  assert_equals "" "$(offenders "$OPS | .id as \$i
    | [.op.parameters[]? | select(.name == \"endpoint_version\" and .in == \"header\")] as \$h
    | if (\$h | length) != 1 then \"\\(\$i) needs exactly one endpoint_version header parameter\"
      else \$h[0] | (
        if .required == true then \"\\(\$i) endpoint_version must be optional (required: false): omitted means the default\" else empty end,
        if (.description // \"\" | length) < 20 then \"\\(\$i) endpoint_version needs a real description\" else empty end,
        if (.schema.enum // []) == [] or ([.schema.enum[] | tostring | test(\"$VERSION_RE\") | not] | any)
          then \"\\(\$i) endpoint_version schema needs an enum of integer major versions (like \\\"1\\\")\"
        elif ((.schema.default // \"\" | tostring) as \$d | [.schema.enum[] | tostring] | index(\$d)) == null
          then \"\\(\$i) endpoint_version schema needs a default that is one of the enum versions\" else empty end) end")" "Every operation must accept an optional, well-described endpoint_version header (integer major, with a default)"
}

function test_responses_return_endpoint_version_header() {
  assert_equals "" "$(offenders "$OPS | .id as \$i | .op.responses | to_entries[] | .key as \$c
    | .value.headers.endpoint_version as \$h
    | if \$h == null then \"\\(\$i) \\(\$c) lacks endpoint_version response header\"
      elif (\$h.description // \"\" | length) < 20 then \"\\(\$i) \\(\$c) endpoint_version header needs a real description\"
      elif \$h.schema.type != \"string\" or ((\$h.schema.pattern // \"\") == \"\" and (\$h.schema.enum // []) == [])
        then \"\\(\$i) \\(\$c) endpoint_version header schema must be a string with a pattern or enum\"
      else empty end")" "Every response must return a well-described endpoint_version header"
}

# Typing rules: precise types in the contract flow into precise Scala types (UUID, Instant, Int/Long/Double) via the templates.
IDLIKE='test("^id$|Id$|_id$")'
function test_ids_are_uuids() {
  assert_equals "" "$(offenders "[ (.. | objects | select(has(\"properties\")) | .properties | to_entries[]
      | select(.key | $IDLIKE) | select((.value | r | .type) == \"string\" and ((.value | r | .format // \"\") != \"uuid\")) | \"field \\(.key)\"),
      ($OPS | .id as \$i | .op.parameters[]? | select(.name | $IDLIKE)
        | select((.schema | r | .type) == \"string\" and ((.schema | r | .format // \"\") != \"uuid\")) | \"\\(\$i) param \\(.name)\") ] | unique[]")" "Id fields and parameters must be type: string, format: uuid"
}

function test_timestamps_are_date_times() {
  assert_equals "" "$(offenders '[.. | objects | select(has("properties")) | .properties | to_entries[]
    | select(.key | test("At$")) | select((.value | r | .type) == "string" and ((.value | r | .format // "") != "date-time")) | .key] | unique[]')" "Fields named *At must be type: string, format: date-time"
}

function test_numbers_declare_a_format() {
  assert_equals "" "$(offenders '[.. | objects | select(.type == "number" or .type == "integer") | select((.format // "") == "")
    | "\(.type) without format (use double/float, int32/int64)"] | unique[]')" "Every number and integer needs a format"
}

function test_constraints_are_on_named_schemas() {
  assert_equals "" "$(offenders '[(.components.schemas // {}) | to_entries[] | .key as $k | ((.value.properties // {}) | to_entries[])
    | select(.value | type == "object" and (has("pattern") or has("minimum") or has("maximum") or has("minLength") or has("maxLength")))
    | "\($k).\(.key): constraint on an inline property; make it a named schema and $ref it"] | unique[]')" "Constraints belong on named schemas (they become opaque types)"
}
