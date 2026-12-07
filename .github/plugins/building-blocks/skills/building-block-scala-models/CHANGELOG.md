# Changelog

## 0.1.0
- New skill. Generates Scala 3 models, circe `ConfiguredCodec`s, `cats.Eq`/`Show`, enums and ScalaCheck Arbitraries (plus a round-trip property test per model) from OpenAPI at build time.
- Requirement -> check -> eval:
  - generated sources compile -> `test_generated_sources_compile` -> eval case 1
  - generated round-trip property tests pass -> `test_generated_round_trip_tests_pass` -> eval case 1
  - generated sources are scalafmt-clean -> `test_generated_sources_are_formatted` -> eval case 1
  - nothing generated is committed -> `test_nothing_generated_is_committed` -> eval case 2
  - ids are `format: uuid` in contracts -> `test_ids_are_uuids` -> eval case 3
  - no secrets in templates -> `test_no_secrets_in_templates` (gitleaks) -> none (generic hygiene)
