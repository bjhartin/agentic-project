---
name: building-block-openapi-contract
description: Create, modify or delete an OpenAPI contract (endpoints, schemas, parameters, responses). Use whenever the agent is about to add, change, rename, deprecate or remove anything in an OpenAPI document. Logs the run to Datadog.
---

# building-block-openapi-contract

Work on OpenAPI contracts, crafted at your own discretion. **Be precise with types**, because they become Scala types via `building-block-scala-models`: ids are `type: string, format: uuid` (fields and parameters named `id`, `*Id`), timestamps are `format: date-time` (`*At`) and dates `format: date`, every `number`/`integer` has a format (`double`/`float`, `int32`/`int64`), closed sets are `enum`s (they become Scala enums). Prefer these over bare strings. **Constraints live in the contract and become types** (parse, don't validate: decoding fails on bad data, so the rest of the code only sees valid values):
- *Single-field rules* (`pattern`, `minimum`/`maximum`, `minLength`/`maxLength`): give the constrained primitive a **named component schema** (`CurrencyCode: {type: string, pattern: '^[A-Z]{3}$'}`, `Amount: {type: number, format: double, minimum: 0}`) and `$ref` it. Never put these keywords on an inline property. Each named schema becomes an opaque type with a smart constructor in `building-block-scala-models`.
- *Exactly-one-of / mutually exclusive fields:* `oneOf` (with a `discriminator`), which becomes a sealed ADT.
- *Other rules over one payload* (e.g. `start <= end`): mark the object schema `x-scala-validated: true` and state the rule in its `description` (readers cannot see the code). The codec then requires a hand-written `Validator[<Schema>]`.
- *Rules that need state or other data* (already shipped, uniqueness, credit): not in the contract; they are algebra errors (`building-block-scala-algebra`).
- *Endpoint versioning:* every operation takes an optional `endpoint_version` request header and every response returns the version that served it. A version is a **positive integer major** (`"1"`, `"2"`), as a string; only breaking changes bump it (compatible additions and fixes do not, and there are no minor or patch versions). The request header is `required: false` with `schema: {type: string, enum: ["1"], default: "1"}`: a client that omits it gets the default. Changing the default is itself a breaking change. Define both once under `components` and `$ref` them.
Contracts live in `contracts/openapi/<service>.yaml`. Run commands in the devcontainer.

Let `BB=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh` and `SKILL=building-block-openapi-contract`.

**Run discipline (measured; earlier runs broke it):** the very first tool call of a run is the start log (step 1), before you read any file or write anything, so `duration_ms` covers the real work. Run start, checks and finish as three separate commands, never chained in one. Never run `checks.sh` without a real `"$trace"`.

1. **Start log:** `trace=$($BB start $SKILL "<Creating|Modifying|Deleting> contract <service>: <change>")`. Use this one `$trace` for the whole run.
2. Make the requested change to the contract.
3. Run `.github/plugins/building-blocks/skills/building-block-openapi-contract/checks.sh "$trace" <changed files>`. On any failure, fix the contract (including pre-existing operations the checks flag) and re-run until it passes. checks.sh logs each failed run itself (verification-failed) because you pass it `"$trace"`; do not log failures yourself. Do not log a finish while still iterating.
4. **Finish log, exactly once, after step 3 ends** (a second finish is refused): `$BB finish $SKILL "<same task text>" "$trace" finished` if checks pass, or `failed` only if you give up and report the failing checks.
5. Report what changed and the `trace_guid`.
6. **Retrospective (required; a run without it is incomplete; after the finish log; nothing is logged):** follow `.github/plugins/skill-authoring/skills/building-block-skill/retrospective.md`: look back at the run for ways this skill could be faster (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) or better (ambiguous instructions, weak checks, missing eval cases). Propose improvements as GitHub issues with `.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-propose.sh` (list, then file or comment), never wait for or ask the user, and do not edit the skill yourself. If there are none, say `Retrospective: no improvements identified.` Your final message always ends with one line starting `Retrospective:` (filed issues, or none).
