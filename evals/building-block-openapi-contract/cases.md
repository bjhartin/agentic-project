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
