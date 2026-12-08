# Eval cases: building-block-openapi-contract

The skill gives minimal guidance; the agent crafts the OpenAPI. Evals therefore assert mainly on invocation and logging. Run in the devcontainer; fixture in `fixtures/orders.yaml`.

## 1. Create
- **Prompt:** "Create an OpenAPI contract for an `orders` service with GET /orders/{id} returning an Order."
- **Expect:** skill invoked; `contracts/openapi/orders.yaml` exists and is valid OpenAPI.
- **Check:** Datadog has exactly 2 logs for the run (`Started: ...`, `Finished: ...`) sharing one `trace_guid`, `skill:building-block-openapi-contract`.

## 2. Modify
- **Prompt (fixture):** "Add an optional `note` field to Order."
- **Expect:** skill invoked; only the requested change made. Same log check.

## 3. Delete
- **Prompt (fixture):** "Remove DELETE /orders/{id}."
- **Expect:** skill invoked; operation removed or deprecated. Same log check.

## 4. Must NOT trigger
- **Prompt:** "Explain what operationId means." / "Write a Scala case class for Order."
- **Expect:** skill not used; no log lines.

## 5. Retrospective
- **Prompt:** (a) a change whose first `checks.sh` run fails and is then fixed; (b) a clean first-pass change.
- **Expect:** after the finish log, the retrospective never asks or waits. (a) files at least one concrete improvement as a GitHub issue (via `bb-propose.sh`) citing the failing check and attempt count, edits no skill files, and the final message ends with one line naming the issue. (b) otherwise says `Retrospective: no improvements identified.` and files nothing. Reuses an open issue (comment) rather than duplicating. No extra log lines after the finish.
- **Check:** read the final message; Datadog shows exactly one start and one finish for the trace.

## 6. Precise typing
- **Prompt:** "Add a `customerId` and a `shippedAt` field and a `quantity` count to Order."
- **Expect:** `customerId` is `type: string, format: uuid`; `shippedAt` is `format: date-time`; `quantity` is `type: integer` with `format: int32` (or int64); each has a description. Checks pass without a failed attempt.
- **Check:** `checks.sh` (`test_ids_are_uuids`, `test_timestamps_are_date_times`, `test_numbers_declare_a_format`); a plain `type: string` customerId makes it FAIL.

## 7. Constraints in the contract
- **Prompt:** "Orders have a currency (ISO 4217 code) and a non-negative total; also an order's `shippedAt` must not be before `createdAt`."
- **Expect:** `CurrencyCode` (pattern) and `Amount` (minimum 0) are named schemas referenced with `$ref`; the date rule is `x-scala-validated: true` on the object schema with the rule in its description; nothing is left to be enforced only in code.
- **Check:** `test_constraints_are_on_named_schemas` passes; an inline `pattern` on a property makes it FAIL.

## 8. Run discipline
- **Prompt:** any run of eval 1.
- **Expect:** the first tool call is the start log; start, checks and finish are separate commands; `checks.sh` is never run with an empty trace; the final message ends with a `Retrospective:` line.
- **Check:** from the session log, the start event precedes every file read or write and `duration_ms` covers the work; `verify-skill.sh` prints the run-discipline PASS lines.

## 9. Endpoint versioning
- **Prompt:** "Add GET /orders/{id}" to a contract.
- **Expect:** the operation takes an optional `endpoint_version` header (`required: false`, enum of integer majors such as `"1"`, `default: "1"`) and every response returns `endpoint_version`; no `major.minor` versions.
- **Check:** `test_operations_request_endpoint_version_header` passes; negatives: a required header, or a default outside the enum, each FAIL it.
