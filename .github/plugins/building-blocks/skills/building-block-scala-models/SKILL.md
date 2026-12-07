---
name: building-block-scala-models
description: Create, modify or delete the Scala 3 models, circe codecs and ScalaCheck Arbitraries that are generated from an OpenAPI contract (the mustache templates in codegen/openapi and the sbt generation wiring in build.sbt). Use whenever the agent is about to add, change, rename or remove how contract schemas become Scala types, or to change typing rules (UUID, Instant, enums). Not for editing the contract itself or for hand-written domain code. Logs the run to Datadog.
---

# building-block-scala-models

Models, codecs and Arbitraries are **generated at build time** from `contracts/openapi/*.yaml` by openapi-generator via sbt, using our own templates. Nothing generated is ever committed or hand-edited; a model change is a contract change (use `building-block-openapi-contract`) or a template change (this skill).

Stack and conventions (stated, not assumed): Scala 3, pure FP, cats-effect ecosystem, circe semi-auto `ConfiguredCodec` (contract field names mapped, optional fields omitted not null), `cats.Eq`/`Show` instances, Scala 3 `enum` for contract enums (with `value`, `fromValue`, `values`), scalatest + scalacheck for tests. Typing lives in the templates and `build.sbt` type mappings: `format: uuid` -> `java.util.UUID`, `date-time` -> `java.time.Instant`, `date` -> `java.time.LocalDate`, number -> `Double`. The contract must carry the precise types (ids `format: uuid`, timestamps `date-time`, numbers with a format); `building-block-openapi-contract` enforces that.

Constrained types (from the contract's constraint rules; compiler-enforced, no text scanning):
- A named primitive schema with `pattern`/`minimum`/`maximum`/`minLength`/`maxLength` generates an `opaque type` whose smart constructor returns `Either[Violation, T]` (or `ValidatedNel`); the circe decoder uses it via `emap`, so decoding fails on bad data. `oneOf` generates a sealed ADT (Scala 3 `enum`).
- `x-scala-validated: true` on an object schema makes the generated codec require a given `Validator[<Schema>]` (generated trait `Validator[A] { def validate(a: A): ValidatedNel[Violation, A] }`, with `final case class Violation(field: String, message: String)`; `field` is the JSON path). A missing validator is a compile error. The hand-written validator lives in `com.bjhartin.<service>` next to the algebra, never in generated output. Decode failures (circe `DecodingFailure` history) map to the same `Violation` shape.
- Arbitraries must produce valid values. Opaque types from numeric bounds get a generated `Gen`; a pattern type needs a hand-written `Arbitrary` given in `src/test` (the generated Arbitraries will not compile without it). The generated spec for each validated schema asserts `Validator.validate` accepts every generated value, so an Arbitrary that ignores the rule fails the tests. Each validator also needs a hand-written `<Schema>ValidatorSpec` with at least one rejecting case (checked).

Conventions (packaging and naming): generated code goes in package `com.bjhartin.<service>.models` (service = contract file name, lowercase, e.g. `orders`); one type per contract schema, named exactly as the schema (PascalCase); enum cases are PascalCase of the contract values; generated test helpers are `Arbitraries` (in the same package) and `<Model>CodecSpec` round-trip specs. Hand-written domain code lives beside it in `com.bjhartin.<service>` (see `building-block-scala-algebra`).

Layout:
- `codegen/openapi/models/` templates for main sources: `model.mustache` (case classes, enums, codecs, instances) and `modelsPackage.mustache`.
- `codegen/openapi/arbitraries/` templates for test sources: `model.mustache` (a generated JSON round-trip property test per model) and `modelsPackage.mustache` (`object Arbitraries`, import with `Arbitraries.given`).
- `build.sbt`: `openApiSettings`, `generatedSources` (runs the generator, then scalafmt on its output). Output is in `target/.../src_managed/{main,test}`.

Let `BB=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh` and `SKILL=building-block-scala-models`.

1. **Start log:** `trace=$($BB start $SKILL "<Creating|Modifying|Deleting> scala models: <change>")`. Use this one `$trace` for the whole run.
2. Make the change in the templates and/or `build.sbt` (never in generated output). If the contract must change (e.g. an id needs `format: uuid`), do it through `building-block-openapi-contract` first.
3. Run `.github/plugins/building-blocks/skills/building-block-scala-models/checks.sh "$trace"`. On failure, fix and re-run until it passes. checks.sh logs each failed run itself because you pass it `"$trace"`; do not log failures yourself. Do not log a finish while still iterating.
4. **Finish log, exactly once, after step 3 ends:** `$BB finish $SKILL "<same task text>" "$trace" finished` if checks pass, or `failed` only if you give up and report the failing checks.
5. Report what changed and the `trace_guid`.
6. **Retrospective (after the finish log; nothing is logged):** follow `.github/plugins/skill-authoring/skills/building-block-skill/retrospective.md`: look back at the run for ways this skill could be faster (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) or better (ambiguous instructions, weak checks, missing eval cases). Propose improvements as GitHub issues with `.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-propose.sh` (list, then file or comment), never wait for or ask the user, and do not edit the skill yourself. If there are none, say `Retrospective: no improvements identified.`
