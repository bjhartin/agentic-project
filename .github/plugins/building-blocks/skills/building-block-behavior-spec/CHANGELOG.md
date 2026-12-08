# Changelog

## 0.1.2
Gap found in the #34 re-run (trace 1097dc71): `checks.sh` passed 13/13 while 4 scenarios were broken, because it only ran `CucumberCodecSpec`. Requirement -> check -> eval:
- A green run means unit tests and feature tests passed -> `test_unit_tests_pass` (`sbt test`) and `test_feature_tests_pass_once_the_world_is_bound` (cucumber over `specs/features`, once a `*HttpWorld.scala` exists) -> eval 7.

## 0.1.1
Fixes from the first agent run (trace 628ba943): start log written after the files, `checks.sh` called with an empty trace, retrospective skipped, global world. Requirement -> check -> eval:
- Run discipline: the start log is the first tool call; start, checks, finish are separate commands; never run `checks.sh` without a real trace -> guidance (run-checks.sh rejects an empty trace) -> eval 6.
- Retrospective is required and the final message ends with a `Retrospective:` line -> guidance, reviewed in eval 6.
- Each scenario acquires its own World (`def acquire: IO[(World, IO[Unit])]`) and releases it in an `After` hook; no global world -> `test_world_is_acquired_per_scenario_and_released` -> eval 1.

## 0.1.0
New skill. Requirement -> check -> eval:
- Specs are Gherkin files under `specs/features/<service>/`, one `Feature:` each -> `test_there_are_feature_files`, `test_each_file_has_one_feature` -> eval 1.
- One behavior per scenario: exactly one `When`, then at least one `Then`; unique names -> `test_each_scenario_has_one_when_followed_by_a_then`, `test_scenario_names_are_unique_within_a_feature` -> eval 1, 2.
- Every scenario is tagged `@op:<operationId>`, and the tags and the contract's operations agree in both directions once a contract exists (the spec comes first and drives the contract) -> `test_every_scenario_is_tagged_with_an_operation`, `test_spec_and_contract_agree_on_operations` -> eval 1, 4.
- Domain language, no HTTP details -> `test_steps_use_domain_language_not_http` -> eval 2.
- Fixtures are data tables with `{uuid}`, `{now}` and named `{uuid:name}` interpolations; do not invent business rules (open questions instead) -> guidance only, reviewed in evals 1 and 3 (the codec spec covers interpolation semantics).
- No secrets -> `test_no_secrets_in_specs`.
- Executable spec: `CucumberCodec`/`Interpolator` (row -> Json of string cells -> circe Codec -> type, and back; `{uuid}`, `{now}`, `{uuid:name}`) ship as templates copied unchanged -> `test_cucumber_templates_are_installed_unchanged`, `test_cucumber_dependency_is_declared`, `test_step_definitions_exist`, `test_steps_compile_and_codec_spec_passes` (strict compiler + 5 codec/interpolation tests) -> eval 1. No JSON parsing of cells: use row-shaped case classes for cucumber.
- Not yet checked: every step in the features has a definition (cucumber dry-run) and running against the live app (needs the endpoint block).
