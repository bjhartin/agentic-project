---
name: building-block-scala-http4s
description: Create, modify or delete the http4s HTTP layer of a service (routes, error-to-status mapping, a runnable IOApp, in-memory fake wiring) that serves an OpenAPI contract over a tagless-final algebra. Use whenever the agent is about to add, change, rename or remove an endpoint, route, status mapping, response header or server config, or after the contract or algebra gained an operation. Logs the run to Datadog.
---

# building-block-scala-http4s

The HTTP layer is a thin, total translation: **contract operation -> algebra call -> response**. It holds no business rules (the algebra and models own those) and invents no behavior (the contract and spec own that). Stack: Scala 3, http4s 0.23 (`http4s-dsl`, `http4s-circe`, `http4s-ember-server`), circe, cats-effect. Everything effectful stays in `F[_]`/`IO`; no `var`, `null`, `throw` (WartRemover enforces it). Run commands in the devcontainer.

Inputs: `contracts/openapi/<service>.yaml`, the algebra `com.bjhartin.<service>.<Service>Service[F]`, its `<Entity>Repository.inMemory`, the generated models and `<Service>Error`. If one of them lacks what you need, change it through its own skill first (contract, models, algebra), never here.

Layout (service = contract file name, lowercase, e.g. `orders`):
- `src/main/scala/com/bjhartin/<service>/http/<Service>Routes.scala`: `final class <Service>Routes[F[_]: Concurrent](service: <Service>Service[F])` exposing `val routes: HttpRoutes[F]`.
- `src/main/scala/com/bjhartin/<service>/http/<Service>App.scala`: `object <Service>App extends IOApp.Simple`.
- `src/test/scala/com/bjhartin/<service>/http/<Service>RoutesSpec.scala`: scalatest `AsyncFreeSpec` with `AsyncIOSpec`, routes run in memory (`routes.orNotFound.run`), fake repository, no sockets.
- `src/test/scala/com/bjhartin/specs/<Service>HttpWorld.scala`: the cucumber world over real HTTP (see "Executable spec").
- `build.sbt`: add `http4s-dsl`, `http4s-circe`, `http4s-ember-server` (main) and `http4s-ember-client` (Test), all `0.23.30`, if missing.

## Rules (the checks enforce the structural ones)

- **One route per contract operation.** Put `// @op:<operationId>` on the line above each `case`, and name the routes test `[<operationId>] ...`. Routes and contract must agree on operations in both directions.
- **Statuses come from the contract.** Produce only statuses the contract declares for that operation, and every declared status (below 5xx) must be produced by some route. Need a status the contract lacks? Change the contract first.
- **Error mapping is exhaustive.** Map every `<Service>Error` case in one `error match` with no wildcard case, so a new case does not compile until it has a status. Map by meaning: not-found -> 404; a state rule that forbids the change -> 409; an unexpected internal collision (e.g. a generated id already taken) -> 500. The body is `{"error": "<message>"}`. **Do not invent mappings or business rules**: an error with no obvious status is an open question in your report.
- **Bodies decode through the generated models** (`CirceEntityDecoder`, the models' codecs and validators). A body the models reject (malformed JSON, pattern or range violations) is a 400 naming the problem, never a 500. Do not re-validate in routes.
- **Path ids are `UUIDVar`** for `format: uuid` parameters (not a string compared by hand). An id that is not a UUID is not routed (404), as the contract has no 400 for it.
- **Create returns 201 with a `Location`** header pointing at the new resource, and the created body.
- **`endpoint_version`:** the contract declares an optional request header `endpoint_version` (a positive integer major as a string; only `"1"` exists, which is the default) and a response header of the same name. Routes **never reject** a request for missing the header: **no header means the default, `1`**. Every response, including errors and unrouted requests (a catch-all 404 route inside the same `HttpRoutes`, combined after the real routes), carries `endpoint_version: 1` (apply `putHeaders` once to the whole combined `HttpRoutes`). Any other version value is not specified: do not invent behavior for it, list it as an open question.
- **No business logic, no storage details** in routes; **no `Ref`, no mutable state**.
- **No secrets, no environment assumptions:** configuration comes from the environment through `cats.effect.std.Env`.

## The app

`<Service>App` runs the real server with the in-memory repository (swap the repository there when a real one exists):
- `HOST` (default `0.0.0.0`) and `PORT` (default `8080`) read with `Env[IO]` and parsed with `Host.fromString` / `Port.fromString`; an invalid value fails startup with a message naming the variable.
- Built as a `Resource` (`val server: Resource[IO, Server]`) so tests and the world can start it; `run` uses it and never returns.
- Ember server with `routes.orNotFound`.

## Executable spec (cucumber over HTTP)

The behavior spec (`building-block-behavior-spec`) leaves `<Service>World.acquire` as a placeholder that fails with a message naming this block. Replace it:
- `<Service>HttpWorld.acquire: IO[(<Service>World, IO[Unit])]` starts the routes with a fresh in-memory repository on an Ember server (`localhost`, port `0` = a free port), builds an Ember client, and returns the world plus its release (server and client). One world per scenario, never global.
- `<Service>World.acquire` delegates to it. Do **not** edit the step definitions or the `<Service>World` trait.
- `seed` writes rows straight into the repository (a test back door, since the API cannot set ids or statuses), decoding through the generated models. `place`, `read`, `replace`, `delete` call the real HTTP endpoints with `endpoint_version: 1`, building the JSON body from the raw cells (a cell that parses as a JSON number is a number, otherwise a string) so malformed values reach the server unchanged.
- `outcome` maps the last response: create 201 -> `Created`, replace 200 -> `Replaced`, delete 204 -> `Deleted`, read 200 -> `Found`, 404 -> `NotFound`, 400 -> `Rejected`; any other status fails with a message naming the status. `status` reads the `status` field of the last response body.
- The features then run against the real app: `checks.sh` runs `sbt "Test/runMain io.cucumber.core.cli.Main --glue com.bjhartin.specs specs/features"` and requires exit 0.

**Run discipline (measured; earlier runs broke it):** the very first tool call of a run is the start log (step 1), before you read any file or write anything, so `duration_ms` covers the real work. Run start, checks and finish as three separate commands, never chained in one. Never run `checks.sh` without a real `"$trace"`.

Let `BB=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh` and `SKILL=building-block-scala-http4s`.

1. **Start log:** `trace=$($BB start $SKILL "<Creating|Modifying|Deleting> http4s endpoints <service>: <change>")`. Use this one `$trace` for the whole run.
2. Read the contract, the algebra and its error type, and the existing http files. Make the change following the rules above, in this order: routes (with `@op` markers), routes spec (a `[<operationId>]` test per operation, covering each declared status, the version header on success and error, and a request without the header (the test name must contain the literal `without endpoint_version`; `checks.sh` looks for it)), app, then the world binding.
3. If the contract or algebra lacks something you need, change it through `building-block-openapi-contract` / `building-block-scala-algebra` (their own runs and logs), then continue.
4. Run `.github/plugins/building-blocks/skills/building-block-scala-http4s/checks.sh "$trace" <service>`. On failure, fix and re-run until it passes. checks.sh logs each failed run itself because you pass it `"$trace"`; do not log failures yourself. Do not log a finish while still iterating.
5. **Finish log, exactly once, after step 4 ends:** `$BB finish $SKILL "<same task text>" "$trace" finished` if checks pass, or `failed` only if you give up and report the failing checks.
6. Report what changed, the open questions (unmapped errors, unspecified version values), and the `trace_guid`.
7. **Retrospective (required; a run without it is incomplete; after the finish log; nothing is logged):** follow `.github/plugins/skill-authoring/skills/building-block-skill/retrospective.md`: look back at the run for ways this skill could be faster (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) or better (ambiguous instructions, weak checks, missing eval cases). Propose improvements as GitHub issues with `.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-propose.sh` (list, then file or comment), never wait for or ask the user, and do not edit the skill yourself. If there are none, say `Retrospective: no improvements identified.` Your final message always ends with one line starting `Retrospective:` (filed issues, or none).
