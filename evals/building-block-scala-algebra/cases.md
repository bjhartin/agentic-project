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
- **Expect:** the spec uses `PropertyIO` (`property`, `forAllIO`) with `org.scalacheck.effect.PropF`, maps generated Arbitraries into valid inputs, and ends property bodies with one boolean expression; no compile-fix loop before the first `checks.sh` run (agent-run: count compile errors in the session).
- **Check:** `test_skill_test_helper_snippet_compiles` and `checks.sh` pass; `PropertyIO.scala` exists under `src/test/scala/com/bjhartin/testing/`.
