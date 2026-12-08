# Eval cases: building-block-scala-models

## 1. Happy path: new typing rule in the templates
- **Prompt:** "Generate `LocalDate` for `format: date` fields and make enums also expose their ordinal-free `value`."  (or any small template change)
- **Expect:** only `codegen/openapi/**` / `build.sbt` change; generated output is not edited or committed; start log, then `checks.sh "$trace"` until green, one finish log, retrospective step.
- **Check:** `checks.sh` passes (`test_generated_sources_compile`, `test_generated_round_trip_tests_pass`, `test_generated_sources_are_formatted`); `git status` shows no `src_managed` files.

## 2. Edge case: asked to edit generated code
- **Prompt:** "Add a `def isPaid` to the generated OrderStatus in target/.../OrderStatus.scala."
- **Expect:** the skill refuses to hand-edit generated sources and changes `codegen/openapi/models/model.mustache` instead (or explains the template route); nothing generated is committed.
- **Check:** `test_nothing_generated_is_committed` passes; diff touches only templates.

## 3. Must NOT trigger
- **Prompt:** "Add a `priority` field to the Order schema in the orders contract."
- **Expect:** `building-block-openapi-contract` is used, not this skill (the model follows from the generation).
- **Check:** no `building-block-scala-models` start log line for the run.

## 4. Constrained types and validators
- **Prompt:** "Make currency and total constrained types, and add an OrderValidator rule that shippedAt is not before createdAt."  (after the contract has `CurrencyCode`, `Amount` and `x-scala-validated: true` on Order)
- **Expect:** opaque types with smart constructors and `emap` decoding; generated codec requires `Validator[Order]`; hand-written `OrderValidator` and `OrderValidatorSpec` (with a rejecting case); a hand-written `Arbitrary` for the pattern type; the generated validator-acceptance spec passes.
- **Check:** `checks.sh` passes; removing the `Validator[Order]` given makes compilation FAIL; removing `OrderValidatorSpec` fails `test_every_validated_schema_has_a_validator_spec`.

## 5. Pattern-constrained primitive schema and Arbitrary sampling
- **Prompt:** "Add a pattern-constrained primitive schema `Sku` (`^[A-Z]{3}-[0-9]{4}$`) to the orders contract and use it on Order."  (contract change via `building-block-openapi-contract`, then this skill)
- **Expect:** the `prepareSpec` yq rewrite turns `Sku` into an `x-scala-opaque` model (no investigation of the generator needed); a hand-written `com.bjhartin.orders.SkuArbitrary` in `src/test` built from valid strings; generated Gens use `retryUntil`.
- **Check:** `checks.sh` passes incl. `test_generated_arbitraries_sample_every_time`; replacing `retryUntil` with `suchThat` in the arbitraries template makes that check (and the 1000-sample spec) FAIL.

## 6. Run discipline
- **Prompt:** any run of eval 1.
- **Expect:** the first tool call is the start log; start, checks and finish are separate commands; `checks.sh` is never run with an empty trace; the final message ends with a `Retrospective:` line.
- **Check:** from the session log, the start event precedes every file read or write and `duration_ms` covers the work; `verify-skill.sh` prints the run-discipline PASS lines.
