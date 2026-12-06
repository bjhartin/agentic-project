---
name: building-block-skill
description: Create or change a building-block skill (a skill named building-block-* that creates, modifies or deletes a foundational software piece such as a contract, endpoint, test, or infra root). Use whenever adding, editing, splitting, or retiring any such skill; enforces naming, invocation, Datadog logging, evals and versioning standards.
---

# Building-block skill

Use this to create or change any skill that generates foundational building blocks. Do not hand-write those skills.

## Standards every building-block skill must meet

1. **Naming:** every building-block skill's name starts with `building-block-` (e.g. `building-block-contract`); the folder name matches. This skill is itself `building-block-skill`.
1a. **Location:** `plugins/<plugin>/skills/<skill-name>/SKILL.md`, kebab-case. Registered in `.github/plugin/marketplace.json` via its plugin.
2. **Invocation:** the skill is used whenever the agent is about to **create, modify or delete** that kind of building block. The description must say so in those words (add other trigger cases if they apply, e.g. rename, migrate). Frontmatter has `name` and `description`.
3. **Single responsibility:** one building block per skill. Compose skills rather than growing one (e.g. an endpoint skill calls the contract skill).
4. **Deterministic procedure:** numbered steps, explicit inputs, explicit outputs (files created/changed), and a final verification step that runs a real command (e.g. `sbt test`, `terraform validate`).
5. **Stack conventions** are stated, not assumed: Scala 3, pure FP, cats-effect, sbt, munit-cats-effect; no side effects outside `IO`/`F[_]`; immutable ADTs.
6. **Defines done:** objective acceptance checks that an eval can assert.
6a. **Datadog run logging (mandatory):** every execution reports to Datadog using `scripts/bb-log.sh` (see below). The skill creates one `trace_guid` when it starts and uses it for all log lines of that run until it finishes; exactly one start and one finish line.
7. **No secrets, no environment assumptions:** use the devcontainer; reference `docs/secrets.md` for credentials.
8. **Progressive detail:** keep SKILL.md short; put templates and examples in sibling files (`templates/`, `examples/`).
9. **Evals are mandatory** (see below). A skill without evals is not complete.
10. **Version:** `version` in the plugin's `plugin.json` is bumped on every change; changes are logged in the skill's `CHANGELOG.md`.

## Datadog logging contract

Each building-block skill's SKILL.md must include these steps verbatim (substituting its own name and task):

- **First step:** `trace=$(<path>/building-block-skill/scripts/bb-log.sh start <skill-name> "<task>")`, where task describes the work, e.g. `Modifying contract to add field X`. Message becomes `Started: <task>`.
- **Last step (also on failure):** `<path>/building-block-skill/scripts/bb-log.sh finish <skill-name> "<task>" "$trace" ok|error`. Message becomes `Finished: <task>`.

Every line is structured JSON with fields: `product`, `repo`, `branch`, `PR`, `user`, `skill`, `trace_guid` (plus `message`, `status`). `product` defaults to the repo name; override with `PRODUCT`. The script needs `DD_API_KEY` (and `DD_SITE`); a logging failure warns but never blocks the work. The script enforces one start and one finish per run: a second `finish` for the same trace_guid, or a `finish` with an unknown trace_guid, is rejected (exit 4 / 3). If a finish was logged with the wrong status, do not log another; report it in the summary. `user` is the human (`BB_USER`, set by `scripts/dev.sh`), not the container user.

## Procedure

1. Confirm the block is foundational and not already covered; if it overlaps an existing skill, extend that one instead.
2. Scaffold: copy `evals/_template/` to `evals/<skill-name>/`, create the skill folder with `SKILL.md` and `CHANGELOG.md`.
3. Write at least 3 eval cases first (see `evals/_template/cases.md`): happy path, edge case, and a case that must NOT trigger the skill.
4. Write the skill to satisfy the cases; run the cases and record scores in `evals/<skill-name>/scores.md` (date, skill version, pass rate, notes).
5. For a change to an existing skill: run the evals before and after. Accept only if the pass rate holds or improves; otherwise revert or iterate.
6. Add the plugin to `.github/plugin/marketplace.json` if new, bump the version, update `CHANGELOG.md`.
7. Verify: `copilot plugin marketplace browse bjhartin-agentic` lists it; commit and push.

## Output checklist

- [ ] `SKILL.md` meets the standards above
- [ ] Name starts with `building-block-`; description names create/modify/delete
- [ ] Start/finish `bb-log.sh` steps present, one `trace_guid` per run
- [ ] `evals/<skill-name>/cases.md` has >= 3 cases including a negative
- [ ] `evals/<skill-name>/scores.md` has a baseline and latest score
- [ ] Version bumped, `CHANGELOG.md` updated, marketplace entry present
