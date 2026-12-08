# Changelog

## 0.2.2
- #32 run discipline: start log is the first tool call; start, checks, finish are separate commands; never `checks.sh` without a real trace; retrospective required and the final message ends with a `Retrospective:` line -> `verify-skill.sh` run-discipline checks (`test_skill_verifies_*`) -> eval 6.

## 0.2.1
- Documented how named primitive schemas reach the templates (`prepareSpec` yq rewrite to `x-scala-opaque`/`x-scala-pattern`), the `<Schema>Arbitrary`/`<Schema>Validator` naming, and `retryUntil` over `suchThat` in generated Gens. Arbitraries template now uses `retryUntil`.
- Requirement -> check -> eval: every generated Arbitrary yields a value on 1000 samples, no `suchThat` -> `test_generated_arbitraries_sample_every_time` -> eval case 5. checks.sh now includes the sbt output tail in the failing assertion messages when sbt fails (bashunit hides hook output; generic diagnostics, no eval).

## 0.2.0
- Constrained types: opaque types with smart constructors for named constrained schemas, sealed ADTs for `oneOf`, `Validator[A]` and `Violation` for `x-scala-validated` schemas, Arbitraries that must satisfy the validators. Requirement -> check -> eval: compile and generated tests (compiler-enforced) -> eval case 4; `test_every_validated_schema_has_a_validator_spec` -> eval case 4.

## 0.1.1
- Documented packaging and naming conventions in SKILL.md.

## 0.1.0
- New skill. Generates Scala 3 models, circe `ConfiguredCodec`s, `cats.Eq`/`Show`, enums and ScalaCheck Arbitraries (plus a round-trip property test per model) from OpenAPI at build time.
- Requirement -> check -> eval:
  - generated sources compile -> `test_generated_sources_compile` -> eval case 1
  - generated round-trip property tests pass -> `test_generated_round_trip_tests_pass` -> eval case 1
  - generated sources are scalafmt-clean -> `test_generated_sources_are_formatted` -> eval case 1
  - nothing generated is committed -> `test_nothing_generated_is_committed` -> eval case 2
  - no secrets in templates -> `test_no_secrets_in_templates` (gitleaks) -> none (generic hygiene)
