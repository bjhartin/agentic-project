# Changelog

## 0.1.0
New skill. Requirement -> check -> eval:
- One route per contract operation (`// @op:<operationId>`), both directions -> `test_every_contract_operation_has_a_route` -> eval 1.
- Each operation has a `[operationId]` routes test -> `test_every_operation_has_a_routes_test` -> eval 1.
- Statuses produced match the contract's declared responses, both directions -> `test_statuses_match_the_contract` -> eval 4.
- Response headers the contract declares are set (`endpoint_version`) -> `test_declared_response_headers_are_set` -> eval 1.
- A request without `endpoint_version` is served with the default version `1`, never rejected -> `test_a_request_without_endpoint_version_is_served` -> eval 2.
- Exhaustive error-to-status mapping, no wildcard -> `test_routes_compile_with_strict_flags_and_their_tests_pass` (a new error case fails to compile) -> eval 3.
- A runnable `IOApp` that answers over HTTP -> `test_there_is_a_runnable_app_per_service`, `test_the_app_runs_locally_and_answers` -> eval 1.
- The behavior spec runs against the real app through the HTTP world -> `test_cucumber_features_pass_against_the_app` -> eval 1.
- No secrets in the http code -> `test_no_secrets_in_http_code`.
- Run discipline and required retrospective (#32) -> `verify-skill.sh` -> eval 6.
