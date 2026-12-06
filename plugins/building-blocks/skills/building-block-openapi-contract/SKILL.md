---
name: building-block-openapi-contract
description: Create, modify or delete an OpenAPI contract (endpoints, schemas, parameters, responses). Use whenever the agent is about to add, change, rename, deprecate or remove anything in an OpenAPI document. Logs the run to Datadog.
---

# building-block-openapi-contract

Work on OpenAPI contracts, crafted at your own discretion. Contracts live in `contracts/openapi/<service>.yaml`. Run commands in the devcontainer.

Let `BB=plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh` and `SKILL=building-block-openapi-contract`.

1. **Start log:** `trace=$($BB start $SKILL "<Creating|Modifying|Deleting> contract <service>: <change>")`. Use this one `$trace` for the whole run.
2. Make the requested change to the contract.
3. **Finish log** (also on failure): `$BB finish $SKILL "<same task text>" "$trace" ok|error`.
4. Report what changed and the `trace_guid`.
