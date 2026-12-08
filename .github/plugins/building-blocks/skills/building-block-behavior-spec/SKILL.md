---
name: building-block-behavior-spec
description: Create, modify or delete a behavioral spec (Gherkin .feature files that state what a service does, in domain language). Use whenever the agent is about to add, change, rename, split or remove a scenario or feature, or before the contract is written or changed for new behavior. The spec comes first and drives the contract. Logs the run to Datadog.
---

# building-block-behavior-spec

A behavioral spec says **what the service does**, before any contract, type or code exists. It is read by people and executed by `cucumber-scala` (see "Executable spec"). So it states behavior in domain language, and it never leaks how the behavior is delivered.

Specs live in `specs/features/<service>/<capability>.feature` (service = the contract file name, lowercase, e.g. `orders`). One `Feature:` per file, one capability per feature. Run commands in the devcontainer.

**Rules for scenarios** (the checks enforce the structural ones):
- **One behavior per scenario**, with a unique name. Shape: `Given` (state), exactly one `When` (the action), `Then` (observable outcome). `And`/`But` continue the previous keyword.
- **Tag every scenario `@op:<operationId>`**, the camelCase operation it exercises (`@op:createOrder`). This ties the spec to the contract: every tag must name an operation in `contracts/openapi/<service>.yaml` once that exists, and every contract operation needs at least one scenario. When a scenario needs an operation or field the contract lacks, change the contract through `building-block-openapi-contract`, never the reverse.
- **Domain language only.** No HTTP verbs, URLs, status codes or JSON in steps. Say "the customer places an order", "the order is not found", not `POST /orders` or `404`. The endpoint block maps outcomes to protocol later.
- **Fixtures are data tables, not hidden steps.** Set up state with a `Given ... :` step followed by a table (one row per entity, columns named as the domain fields). Use a hidden-construction step ("Given a typical order") only when the data is incidental, and say so in its wording. Table values may use interpolations: `{uuid}` (fresh id), `{now}` (current instant), and named ones such as `{uuid:alice}` (a generated id reused wherever `{uuid:alice}` appears in the scenario).
- **Cover the behavior the user states, plus the contract's own rules:** the happy path, each constraint violation (a malformed value, a missing field), not-found, and each state-dependent rule the user gave. **Do not invent business rules.** A rule you think is missing is an open question in your report, not a scenario.
- Plain steps are one sentence; the table carries the detail.

Example (shape only):

```gherkin
Feature: Order lifecycle

  @op:getOrderById
  Scenario: A placed order can be read back
    Given these orders exist:
      | id         | status  | total |
      | {uuid:o1}  | Pending | 12.50 |
    When the customer reads order {uuid:o1}
    Then the order has status Pending
```

Let `BB=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh` and `SKILL=building-block-behavior-spec`.

## Executable spec (cucumber-scala)

The spec is also code: `cucumber-scala_3` step definitions in `src/test/scala/com/bjhartin/specs/` run the features. Start from the templates in this skill's `templates/` dir:
- `CucumberCodec.scala` and `CucumberCodecSpec.scala` go **unchanged** to `src/test/scala/com/bjhartin/testing/cucumber/` (a check compares them to the templates). `CucumberCodec[A]` turns a table row (`Map[String,String]`) into `A` as row -> Json (every cell a JSON string, no parsing) -> `A`'s circe `Codec`, and back through the same Codec. Define small row-shaped case classes for cucumber use only (String fields, or types whose codec reads strings, such as the generated opaque types) and map them to domain values in the step. `Interpolator` expands `{uuid}`, `{now}`, and named `{uuid:alice}` (stable per scenario); add generators through `Interpolator.create(Map("email" -> IO(...)))`, never by editing the template.
- Add `"io.cucumber" %% "cucumber-scala" % "9.3.0" % Test` to `build.sbt` if missing.
- Step definitions are **table-first**: a `Given these orders exist:` step takes a `DataTable`, runs each row through `Interpolator.row` then `CucumberCodec[A].fromRow`, and fails the step on `Left`. Steps stay in domain language and call a small test-side `World` trait. Negative scenarios (malformed values) must use a raw row path, because opaque types reject bad data at decode.
- **The World is acquired per scenario, never held globally.** `<Service>World.scala` defines the trait plus `def acquire: IO[(<Service>World, IO[Unit])]` (the world and its release). The steps class calls `acquire` once in its constructor (cucumber creates one instance per scenario, so each scenario gets fresh state) and releases it in an `After` hook. `acquire` starts as a placeholder whose calls fail with a message naming the missing block; `building-block-scala-http4s` replaces it with one that talks to the running app, so do not edit the steps for that.
- Until the http4s block binds it, step definitions are compiled, not run. `checks.sh` runs all unit tests (`sbt test`) always, and runs every scenario against the app as soon as a `*HttpWorld.scala` exists; a green `checks.sh` therefore means unit and feature tests passed. After a spec or step change, a scenario you did not touch can break (for example a new optional table column), so rely on the full run, not on the new scenario alone.


**Run discipline (measured; earlier runs broke it):** the very first tool call of a run is the start log (step 1), before you read any file or write anything, so `duration_ms` covers the real work. Run start, checks and finish as three separate commands, never chained in one. Never run `checks.sh` without a real `"$trace"`.

1. **Start log:** `trace=$($BB start $SKILL "<Creating|Modifying|Deleting> behavior spec <service>: <change>")`. Use this one `$trace` for the whole run.
2. Write or change the `.feature` files. Take behavior from the user's request and the existing contract; list anything unclear as open questions.
3. If the spec needs operations or fields the contract lacks, make that change through `building-block-openapi-contract` (its own run and logs), then continue.
3b. Install or update the cucumber templates and step definitions as described in "Executable spec".
4. Run `.github/plugins/building-blocks/skills/building-block-behavior-spec/checks.sh "$trace" <changed files or dirs>`. On failure, fix and re-run until it passes. checks.sh logs each failed run itself because you pass it `"$trace"`; do not log failures yourself. Do not log a finish while still iterating.
5. **Finish log, exactly once, after step 4 ends:** `$BB finish $SKILL "<same task text>" "$trace" finished` if checks pass, or `failed` only if you give up and report the failing checks.
6. Report what changed, the open questions, and the `trace_guid`.
7. **Retrospective (required; a run without it is incomplete; after the finish log; nothing is logged):** follow `.github/plugins/skill-authoring/skills/building-block-skill/retrospective.md`: look back at the run for ways this skill could be faster (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) or better (ambiguous instructions, weak checks, missing eval cases). Propose improvements as GitHub issues with `.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-propose.sh` (list, then file or comment), never wait for or ask the user, and do not edit the skill yourself. If there are none, say `Retrospective: no improvements identified.` Your final message always ends with one line starting `Retrospective:` (filed issues, or none).
