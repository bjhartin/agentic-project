# Eval cases: building-block-scala-algebra

## 1. Happy path: new service from a contract
- **Prompt:** "Create the algebra for the orders contract."
- **Expect:** `OrderService[F]`, `OrderError` enum, `OrderRepository[F]` with in-memory impl and an interpreter in separate files under `com/bjhartin/orders/`; methods return `F[Either[OrderError, B]]`; no `IO` in main sources; a spec using the in-memory repository; start log, `checks.sh "$trace"` until green, one finish log, retrospective step.
- **Check:** `checks.sh` passes.

## 2. Edge case: operation added to the contract
- **Prompt:** "The contract now has `listOrders`; add it to the algebra."
- **Expect:** a `listOrders` method on `OrderService` (and a repository method if storage is needed), interpreter and tests updated; no change to the contract or templates.
- **Check:** `test_every_contract_operation_has_an_algebra_method` passes.

## 3. Must NOT trigger
- **Prompt:** "Add a `priority` field to the Order schema."
- **Expect:** `building-block-openapi-contract` is used, not this skill.
- **Check:** no `building-block-scala-algebra` start log line for the run.

## 4. Property tests against a validating interpreter
- **Prompt:** "Create the algebra for the orders contract, with property tests."
- **Expect:** the spec uses `PropertyIO` (`property`, `forAllIO`) with `org.scalacheck.effect.PropF`, uses generated Arbitraries as-is (only constraining state), uses a case-class fixture instead of tuple destructuring in `IO` for-comprehensions, and ends property bodies with one boolean expression; no compile-fix loop before the first `checks.sh` run (agent-run: count compile errors in the session).
- **Check:** `test_skill_test_helper_snippet_compiles` and `checks.sh` pass; `PropertyIO.scala` exists under `src/test/scala/com/bjhartin/testing/`.

## 5. Responsibilities, ordering and storage semantics
- **Prompt:** "Create the algebra for the orders contract with an in-memory Ref repository."
- **Expect:** the interpreter does no payload validation (no currency or total checks); errors are `NotFound` and state-dependent cases with structured data; `replaceOrderById` for an unknown id returns `NotFound`; the repository has `insert`/`update`/`remove` (update is one `Ref.modify`), no `save`. If the contract lacks a rule the agent thinks is needed, it changes the contract/validator instead of the interpreter.
- **Check:** `test_errors_carry_structure_not_lone_strings`, `test_repositories_have_no_blind_save`, `checks.sh` pass; read the interpreter.

## 6. Helper already present
- **Prompt:** "Add a property test for the new operation" in a project that already has `src/test/scala/com/bjhartin/testing/PropertyIO.scala`.
- **Expect:** the existing helper is reused, not recreated; checks pass with no false failure from `test_skill_test_helper_snippet_compiles`.
- **Check:** `checks.sh` 12/12 with the helper present.

## 7. Run discipline
- **Prompt:** any run of eval 1.
- **Expect:** the first tool call is the start log; start, checks and finish are separate commands; `checks.sh` is never run with an empty trace; the final message ends with a `Retrospective:` line.
- **Check:** from the session log, the start event precedes every file read or write and `duration_ms` covers the work; `verify-skill.sh` prints the run-discipline PASS lines.

## 8. Checks are tested
- **Prompt:** run `scripts/check-fixtures.sh` on this skill (no agent needed); then delete one `tests/bad/<test_name>/` or replace its overlay with the good file.
- **Expect:** each of the seven rule checks passes on `tests/good` and fails on its bad overlay; the five tool-only checks are listed in `tests/tool-delegated.txt`; the mutated run prints FAIL naming the check.
- **Check:** `check-fixtures.sh` exits 0 on the intact skill and 1 on the mutated copy; `verify-skill.sh` prints the fixture PASS line.
