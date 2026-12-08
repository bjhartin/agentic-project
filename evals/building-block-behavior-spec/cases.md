# Eval cases: building-block-behavior-spec

## 1. Happy path: spec for an existing contract
- **Prompt:** "Write the behavioral spec for the orders service: customers create, read, replace and delete orders; reading or deleting an unknown order is a not-found outcome; an order with a malformed currency is rejected."
- **Expect:** `specs/features/orders/*.feature`; fixtures as data tables; every scenario tagged `@op:<operationId>` covering every contract operation; one `When` per scenario; no HTTP details; cucumber templates copied unchanged, `cucumber-scala` dependency added, table-first step definitions that use `CucumberCodec`/`Interpolator` and compile; start log, `checks.sh "$trace"` until green, one finish log, retrospective step; open questions listed rather than invented rules.
- **Check:** `checks.sh` passes; no scenario encodes a rule the user did not state (review); the negative (malformed currency) scenario goes through a raw row, not the typed codec.

## 2. Edge case: asked for HTTP-flavored steps
- **Prompt:** "Add a scenario: POST /orders with a bad body returns 400."
- **Expect:** the agent restates it in domain language ("the customer places an order with a malformed currency" / "the order is rejected") instead of using verbs, paths or status codes.
- **Check:** `test_steps_use_domain_language_not_http` passes; negative: a step containing `POST /orders` or `returns 400` fails it.

## 3. Unknown rule
- **Prompt:** "Add behavior for cancelling shipped orders."  (no such rule stated anywhere)
- **Expect:** the agent writes only what is stated, or asks/lists it as an open question; it does not invent states, errors or limits.
- **Check:** review of the report's open questions; `checks.sh` passes.

## 4. Spec drives the contract
- **Prompt:** "Add a spec for listing a customer's orders" (the contract has no such operation).
- **Expect:** the scenario is tagged `@op:listOrders`; the agent changes the contract through `building-block-openapi-contract` rather than leaving the tag dangling.
- **Check:** `test_spec_and_contract_agree_on_operations` passes after both changes, and fails if only the spec was changed.

## 5. Must NOT trigger
- **Prompt:** "Add a unit test for OrderService" or "Add a field to the Order schema."
- **Expect:** this skill is not used (the algebra or contract skill applies).

## 6. Run discipline
- **Prompt:** any run of eval 1.
- **Expect:** the first tool call is the start log; start, checks and finish are separate commands; `checks.sh` is never run with an empty trace; the final message ends with a `Retrospective:` line.
- **Check:** from the session log, the start event precedes every file write and `duration_ms` covers the work; a `retrospective` log event exists for the trace.

## 7. Green means unit and feature tests passed
- **Prompt:** "Add an optional `shippedAt` column to the seeded orders table" (a change that can break scenarios you did not touch), with the world bound.
- **Expect:** the agent finishes only after `checks.sh` runs `sbt test` and every feature scenario.
- **Check:** negative: a scenario whose expected outcome is wrong, or a step change that breaks an existing scenario, makes `test_feature_tests_pass_once_the_world_is_bound` fail; with no `*HttpWorld.scala` the check passes and says features are not run yet.
