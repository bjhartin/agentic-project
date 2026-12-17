# Changelog

## 0.3.4
- Checks are tested (meta 0.11.0): `checks.sh` honours `CHECK_ROOT` and skips its sbt build under it; `tests/good`, `tests/bad/<test_name>/` for the seven rule checks and `tests/tool-delegated.txt` for the five tool-only ones. No behaviour change for runs -> `check-fixtures.sh` / `verify-skill.sh` fixture line -> eval 8.

## 0.3.3
- #32 run discipline: start log is the first tool call; start, checks, finish are separate commands; never `checks.sh` without a real trace; retrospective required and the final message ends with a `Retrospective:` line -> `verify-skill.sh` run-discipline checks (`test_skill_verifies_*`) -> eval 7.

## 0.3.2
- Test pattern (#21): use a case-class fixture instead of tuple patterns in `IO` for-comprehensions (no `withFilter`); generated Arbitraries are valid by construction, so only constrain state instead of mapping them into valid inputs.
- No new check (guidance only) -> eval case 4.

## 0.3.1
- Fix (#20): `test_skill_test_helper_snippet_compiles` compiles the SKILL.md block in its own package, so it no longer collides with the project's own `PropertyIO.scala` (which the skill tells you to create).

## 0.3.0
- Responsibility moved: payload validation belongs to the models layer (types and `Validator`, enforced at decode); the algebra receives valid input and only reports `NotFound` and state-dependent errors. Also: failure order (NotFound, then state rules), explicit atomic repository methods (no blind save/upsert).
- Requirement -> check -> eval: no lone-String error cases -> `test_errors_carry_structure_not_lone_strings` -> eval case 5; no blind save -> `test_repositories_have_no_blind_save` -> eval case 5; no payload re-validation and failure order -> none (guidance) -> eval case 5.

## 0.2.0
- Added a "Test pattern" section to SKILL.md: scalacheck-effect `PropF` gotchas, a `PropertyIO` helper (compiled by a check), and guidance to map generated Arbitraries into valid domain inputs. Resolves issue #16.
- New check -> eval: `test_skill_test_helper_snippet_compiles` -> eval case 4.

## 0.1.0
- New skill. Creates, changes or removes a tagless-final algebra per OpenAPI contract, its error enum, its interpreter and its repository.
- Requirement -> check -> eval:
  - compiles under tpolecat strict flags and WartRemover (no var/null/throw/return/casts) -> `test_compiles_with_strict_flags_and_warts` -> eval case 1
  - service tests pass -> `test_service_tests_pass` -> eval case 1
  - one method per contract operationId -> `test_every_contract_operation_has_an_algebra_method` -> eval case 2
  - algebra is a trait over F[_], no concrete effect -> `test_algebras_are_traits_over_f_without_a_concrete_effect` -> eval case 1
  - interpreter polymorphic in F, MonadThrow or stronger -> `test_interpreters_are_polymorphic_in_f_with_monadthrow_or_stronger` -> eval case 1
  - errors are an enum, methods return F[Either[Error, B]] -> `test_errors_are_enums_and_methods_return_either` -> eval case 1
  - no println -> `test_no_println_or_console_output` -> none (generic hygiene)
  - scalafmt clean -> `test_sources_are_formatted` -> none (generic hygiene)
  - no secrets -> `test_no_secrets_in_sources` (gitleaks) -> none (generic hygiene)
