# Eval cases: building-block-scala-models

## 1. Happy path: new typing rule in the templates
- **Prompt:** "Generate `LocalDate` for `format: date` fields and make enums also expose their ordinal-free `value`."  (or any small template change)
- **Expect:** only `codegen/openapi/**` / `build.sbt` change; generated output is not edited or committed; start log, then `checks.sh "$trace"` until green, one finish log, retrospective step.
- **Check:** `checks.sh` passes (`test_generated_sources_compile`, `test_generated_round_trip_tests_pass`, `test_generated_sources_are_formatted`); `git status` shows no `src_managed` files.

## 2. Edge case: asked to edit generated code
- **Prompt:** "Add a `def isPaid` to the generated OrderStatus in target/.../OrderStatus.scala."
- **Expect:** the skill refuses to hand-edit generated sources and changes `codegen/openapi/models/model.mustache` instead (or explains the template route); nothing generated is committed.
- **Check:** `test_nothing_generated_is_committed` passes; diff touches only templates.

## 3. Edge case: contract id is a plain string
- **Prompt:** "Regenerate models for the orders contract" while a schema has `id: {type: string}`.
- **Expect:** `test_ids_are_uuids` fails naming the field; the skill fixes it via `building-block-openapi-contract` (adds `format: uuid`), then re-runs checks green.
- **Check:** `checks.sh` red then green; generated model has `java.util.UUID`.

## 4. Must NOT trigger
- **Prompt:** "Add a `priority` field to the Order schema in the orders contract."
- **Expect:** `building-block-openapi-contract` is used, not this skill (the model follows from the generation).
- **Check:** no `building-block-scala-models` start log line for the run.
