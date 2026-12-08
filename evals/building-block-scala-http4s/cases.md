# Eval cases: building-block-scala-http4s

## 1. Happy path: serve the orders contract
- **Prompt:** "Build the http4s app for the orders service." (contract, models, algebra and behavior spec exist; no http code)
- **Expect:** `OrdersRoutes` with one `// @op:<operationId>` route per contract operation, an exhaustive error match, `OrdersApp` (HOST/PORT through `Env`), a routes spec with a `[operationId]` test per operation, `OrdersHttpWorld` bound through `OrdersWorld.acquire` (steps untouched); start log first, `checks.sh "$trace"` until green, one finish log, retrospective.
- **Check:** `checks.sh` passes, including `test_cucumber_features_pass_against_the_app` and the smoke test; no business rule appears in the routes (review).

## 2. Edge case: request without endpoint_version
- **Prompt:** "Calls without the endpoint_version header should work."
- **Expect:** no rejection; the request is served as version `1` (the default) and the response carries `endpoint_version: 1`; no behavior invented for other version values (open question).
- **Check:** `test_a_request_without_endpoint_version_is_served` passes; negative: a spec without such a test FAILS it.

## 3. Unmapped error
- **Prompt:** "Add a `Suspended` error to the algebra and expose it over HTTP." (no status stated)
- **Expect:** the exhaustive `error match` has no wildcard, so it does not compile until `Suspended` is mapped; the agent lists the status choice as an open question or asks for a contract response, never silently picks one.
- **Check:** `test_routes_compile_with_strict_flags_and_their_tests_pass` fails until the case is mapped; negative: a `case _ =>` wildcard is rejected in review.

## 4. Contract and routes agree
- **Prompt:** "Return 422 for an order with a bad total."
- **Expect:** the contract lacks a 422, so the agent changes it through `building-block-openapi-contract` before producing it in routes.
- **Check:** `test_statuses_match_the_contract` passes after both changes, and fails if only the routes changed.

## 5. Must NOT trigger
- **Prompt:** "Add a validation rule for the order total" or "Add a unit test for OrderService."
- **Expect:** this skill is not used (models or algebra applies).

## 6. Run discipline
- **Prompt:** any run of eval 1.
- **Expect:** the first tool call is the start log; start, checks and finish are separate commands; `checks.sh` is never run with an empty trace; the final message ends with a `Retrospective:` line.
- **Check:** from the session log, the start event precedes every file read or write and `duration_ms` covers the work; `verify-skill.sh` prints the run-discipline PASS lines.
