---
name: building-block-openapi-contract
description: Create, modify or delete an OpenAPI contract (endpoints, schemas, parameters, responses). Use whenever the agent is about to add, change, rename, deprecate or remove anything in an OpenAPI document. Logs the run to Datadog.
---

# building-block-openapi-contract

Work on OpenAPI contracts, crafted at your own discretion. **Be precise with types**, because they become Scala types via `building-block-scala-models`: ids are `type: string, format: uuid` (fields and parameters named `id`, `*Id`), timestamps are `format: date-time` (`*At`) and dates `format: date`, every `number`/`integer` has a format (`double`/`float`, `int32`/`int64`), closed sets are `enum`s (they become Scala enums). Prefer these over bare strings. **Declare constraints in the contract, not only in code**: `pattern` (e.g. `^[A-Z]{3}$` for an ISO 4217 code), `minimum`/`maximum`, `minLength`/`maxLength`, `minItems`. Anything a client could violate and the service would reject belongs in the schema, so clients, docs and generated tests see it; only rules the schema cannot express (cross-field, state-dependent) stay in the interpreter. Contracts live in `contracts/openapi/<service>.yaml`. Run commands in the devcontainer.

Let `BB=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh` and `SKILL=building-block-openapi-contract`.

1. **Start log:** `trace=$($BB start $SKILL "<Creating|Modifying|Deleting> contract <service>: <change>")`. Use this one `$trace` for the whole run.
2. Make the requested change to the contract.
3. Run `.github/plugins/building-blocks/skills/building-block-openapi-contract/checks.sh "$trace" <changed files>`. On any failure, fix the contract (including pre-existing operations the checks flag) and re-run until it passes. checks.sh logs each failed run itself (verification-failed) because you pass it `"$trace"`; do not log failures yourself. Do not log a finish while still iterating.
4. **Finish log, exactly once, after step 3 ends** (a second finish is refused): `$BB finish $SKILL "<same task text>" "$trace" finished` if checks pass, or `failed` only if you give up and report the failing checks.
5. Report what changed and the `trace_guid`.
6. **Retrospective (after the finish log; nothing is logged):** follow `.github/plugins/skill-authoring/skills/building-block-skill/retrospective.md`: look back at the run for ways this skill could be faster (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) or better (ambiguous instructions, weak checks, missing eval cases). Propose improvements as GitHub issues with `.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-propose.sh` (list, then file or comment), never wait for or ask the user, and do not edit the skill yourself. If there are none, say `Retrospective: no improvements identified.`
