# Changelog

## 0.8.0
- Simpler endpoint versioning: a version is a positive **integer major** (`"1"`), bumped only for breaking changes (no minor or patch). The `endpoint_version` request header is optional with `default: "1"` (omitted = default); the response header returns the serving major. Requirement -> check -> eval: `test_operations_request_endpoint_version_header` (optional, integer-major enum, default in enum) -> eval 9; the response-header check is unchanged -> eval 9. Fixtures and `orders.yaml` migrated from `major.minor`.

## 0.7.1
- #32 run discipline: start log is the first tool call; start, checks, finish are separate commands; never `checks.sh` without a real trace; retrospective required and the final message ends with a `Retrospective:` line -> `verify-skill.sh` run-discipline checks (`test_skill_verifies_*`) -> eval 8.

## 0.7.0
- Constraints become types: single-field constraints go on named component schemas, exclusivity uses `oneOf`, payload-wide rules use `x-scala-validated: true` plus a description; state-dependent rules stay out of the contract. Requirement -> check -> eval: `test_constraints_are_on_named_schemas` -> eval case 7; the rest is guidance -> eval case 7.

## 0.6.0
- Typing rules in the contract: ids `format: uuid`, `*At` fields `format: date-time`, every number/integer has a format (SKILL.md states them). Requirement -> check -> eval: `test_ids_are_uuids`, `test_timestamps_are_date_times`, `test_numbers_declare_a_format` -> eval case 6.

## 0.5.0
- Added the retrospective step (after the finish log) required by building-block-skill 0.8.0: file speed and quality improvements as GitHub issues via `bb-propose.sh` (never wait for the user, never self-edit). Enforced by `verify-skill.sh` -> eval case 5.

## 0.4.0
- checks.sh takes the trace_guid and logs `verification-failed` itself on each failed run; finish status is `finished`/`failed`.

## 0.3.0
- Eval run ("add a PUT") found the finish was logged as `error` mid-loop, which blocked the later `ok`. SKILL.md now says: log finish exactly once, after the checks loop ends. checks.sh accepts target args. Re-run: checks pass, one start + one ok finish.
- Requirements enforced by checks.sh (redocly, yq/jq):
  - contract validates with OpenAPI tooling -> test_contracts_validate_with_openapi_tooling
  - all operations, parameters, models and fields have descriptions -> test_operations/parameters/models/fields_have_descriptions
  - every endpoint requests `endpoint_version` (required header, enum of versions starting at 1.0, well described) -> test_operations_request_endpoint_version_header
  - every response returns a well-described `endpoint_version` header -> test_responses_return_endpoint_version_header
- Eval fixture `evals/building-block-openapi-contract/fixtures/compliant.yaml` passes all checks. Eval cases not yet written for these (the baseline `orders.yaml` fails 6 of 8).

## 0.2.1
- checks.sh converted to bashunit (`test_declares_openapi_version`).

## 0.2.0
- Add checks.sh and run it before the finish log.

## 0.1.0
- Minimal: trigger on create/modify/delete, Datadog start/finish logging. OpenAPI crafting left to the agent.
