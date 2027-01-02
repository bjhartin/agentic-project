---
name: building-block-skill
description: Create or change a building-block skill (a skill named building-block-* that creates, modifies or deletes a foundational software piece such as a contract, endpoint, test, or infra root). Use whenever adding, editing, splitting, or retiring any such skill; enforces naming, invocation, Datadog logging, evals and versioning standards.
---

# Building-block skill

Use this to create or change any skill that generates foundational building blocks. Do not hand-write those skills.

## Standards every building-block skill must meet

1. **Naming:** every building-block skill's name starts with `building-block-` (e.g. `building-block-contract`); the folder name matches. This skill is itself `building-block-skill`.
1a. **Location:** `.github/plugins/<plugin>/skills/<skill-name>/SKILL.md`, kebab-case. Registered in `.github/plugin/marketplace.json` via its plugin.
2. **Invocation:** the skill is used whenever the agent is about to **create, modify or delete** that kind of building block. The description must say so in those words (add other trigger cases if they apply, e.g. rename, migrate). Frontmatter has `name` and `description`.
3. **Single responsibility:** one building block per skill. Compose skills rather than growing one (e.g. an endpoint skill calls the contract skill).
4. **Deterministic procedure:** numbered steps, explicit inputs, explicit outputs (files created/changed), and a final verification step that runs a real command (e.g. `sbt test`, `terraform validate`).
5. **Stack conventions** are stated, not assumed: Scala 3, pure FP, cats-effect, sbt, munit-cats-effect; no side effects outside `IO`/`F[_]`; immutable ADTs.
6. **Defines done:** objective acceptance checks that an eval can assert.
6a. **Datadog run logging (mandatory):** every execution reports to Datadog using `scripts/bb-log.sh` (see below). The skill creates one `trace_guid` when it starts and uses it for all log lines of that run until it finishes; exactly one start and one finish line.
6b. **Checks script (mandatory):** every building-block skill has exactly one deterministic quality script, `checks.sh`, in its own skill folder next to `SKILL.md` (skills are folders, so no name-prefix scheme is needed). Start from `templates/checks.sh`. It is the single entry point and is a [bashunit](https://bashunit.com) test file (installed in the devcontainer): one `test_*` function per check, colored consistent output, exit 0 only if all pass, no side effects. A test may run other scripts or tools; `checks.sh` is still the only entry point (`./checks.sh <trace_guid> [targets]`). SKILL.md must not duplicate the checks; it only says to run `checks.sh` on the changed targets, fix failures and re-run until it passes (the agentic loop), and only then log finish `ok`. If checks cannot pass, log finish `error` and report the failing lines. When the user supplies checks, add them as tests in `checks.sh`. **Checks are themselves tested:** every rule check (grep/yq/awk logic) ships with a known-good tree and a known-bad overlay under the skill's `tests/` (`tests/good/`, `tests/bad/<test_name>/`), and `scripts/check-fixtures.sh <skill-dir>` must show it passing on good and failing on bad. `checks.sh` honours `CHECK_ROOT` (the tree to check) and skips its build step when set. Tests that only call a tool (sbt, scalafmt, gitleaks) are listed in `tests/tool-delegated.txt` instead. `verify-skill.sh` enforces this; the skills that predate the rule are grandfathered until their checks next change.
6c. **Retrospective (mandatory):** every building-block skill ends with a retrospective step *after* the finish log (so it is not part of `duration_ms`): the agent reflects on the run and, if it sees ways to make the skill faster or better, files each as a GitHub issue (via `scripts/bb-propose.sh`, in the repo that owns the skills) for the user to approve later by assigning it to Copilot. It never waits for or asks the user anything (the user may be away, or the run may be one step of a larger piece of work), never edits the skill itself, and says "no improvements identified" rather than inventing suggestions. The criteria and procedure live once in `retrospective.md` next to this file; each skill's last step points to it (see "Retrospective contract" below).
6d. **Run discipline (mandatory, measured):** every SKILL.md carries the "Run discipline" paragraph (see "Run discipline contract") and its retrospective step is marked required and tells the agent that its final message ends with a `Retrospective:` line. Without these, runs write files before the start log (so `duration_ms` is meaningless), call `checks.sh` with an empty trace, and skip the retrospective.
7. **No secrets, no environment assumptions:** use the devcontainer; reference `docs/secrets.md` for credentials.
8. **Progressive detail:** keep SKILL.md short; put templates and examples in sibling files (`templates/`, `examples/`).
9. **Evals are mandatory** (see below). A skill without evals is not complete.
10. **Version:** `version` in the plugin's `plugin.json` is bumped on every change; changes are logged in the skill's `CHANGELOG.md`.
11. **Diagram:** every building-block skill (except this meta skill) is a node in the dependency diagram `docs/building-blocks.md`: a node labelled with the skill name minus `building-block-`, a `click <id> href "building-blocks/<short-name>.md"` link to its block doc (`docs/building-blocks/<short-name>.md`, which exists; copy the structure of an existing one), and arrows for its dependencies (`A --> B`: B is built from what A defines, so A comes first). A block with no arrow is not connected to anything. `verify-skill.sh` enforces node, link, doc and at least one arrow.

## Datadog logging contract

Each building-block skill's SKILL.md must include these steps verbatim (substituting its own name and task):

- **First step:** `trace=$(<path>/building-block-skill/scripts/bb-log.sh start <skill-name> "<task>")`, where task describes the work, e.g. `Modifying contract to add field X`. Message becomes `Started: <task>`.
- **Running checks:** always `<skill-folder>/checks.sh "$trace" [targets]`. `checks.sh` itself logs `verification-failed` on every failing run (via `scripts/run-checks.sh`); the skill never logs it by hand. Message becomes `Verification failed: <task>`; the line carries `attempt` (1, 2, ...) and `failing_checks`. A run with three failed attempts logs: started, verification-failed x3, finished.
- **Last step (also on failure):** `<path>/building-block-skill/scripts/bb-log.sh finish <skill-name> "<task>" "$trace" finished|failed`. Message becomes `Finished: <task>` or `Failed: <task>`. Statuses are `started`, `verification-failed`, `finished`, `failed`.

Every line is structured JSON with fields: `product`, `repo`, `branch`, `PR`, `user`, `skill`, `trace_guid` (plus `message`, `status`, and on verification-failed lines `attempt`, `failing_checks`). `product` defaults to the repo name; override with `PRODUCT`. The script needs `DD_API_KEY` (and `DD_SITE`); a logging failure warns but never blocks the work. The script enforces one start and one finish per run: a second `finish` for the same trace_guid, or a `finish` with an unknown trace_guid, is rejected (exit 4 / 3); nothing may be logged after the finish. If a finish was logged with the wrong status, do not log another; report it in the summary. `user` is the human (`BB_USER`, container env), not the container user.

## Retrospective contract

Each building-block skill's SKILL.md must end with this step, after its finish-log step (substituting the path):

- **Retrospective (required; a run without it is incomplete; after the finish log; nothing is logged):** follow `<path>/building-block-skill/retrospective.md`: look back at the run for ways the skill could be faster (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) or better (ambiguous instructions, weak checks, missing eval cases). Propose improvements as GitHub issues with `<path>/building-block-skill/scripts/bb-propose.sh` (list, then file or comment), never wait for or ask the user, and do not edit the skill yourself. If there are none, say `Retrospective: no improvements identified.` Your final message always ends with one line starting `Retrospective:` (filed issues, or none).

## Run discipline contract

Each building-block skill's SKILL.md must carry this paragraph, immediately before its numbered procedure:

> **Run discipline (measured; earlier runs broke it):** the very first tool call of a run is the start log (step 1), before you read any file or write anything, so `duration_ms` covers the real work. Run start, checks and finish as three separate commands, never chained in one. Never run `checks.sh` without a real `"$trace"`.

Apply accepted proposals only through this skill (see "Modifying an existing building-block skill").

## Procedure

1. Confirm the block is foundational and not already covered; if it overlaps an existing skill, extend that one instead.
2. Scaffold: copy `evals/_template/` to `evals/<skill-name>/`, create the skill folder with `SKILL.md` and `CHANGELOG.md`.
2a. **Ask about checks (new skills):** before writing `checks.sh`, ask the user which checks it should enforce, in one batched request together with any other open questions (per the project's batch-input rule). Propose a tailored shortlist for this block type, e.g. lint/schema validation, compile/tests, breaking-change or compatibility diff, naming/convention rules, secret scan (`gitleaks`), formatting. Let the user accept, drop, edit or add checks. Record the agreed checks as `test_*` functions in the single `checks.sh`. If the user defers, add only the minimal checks you can justify and say so in the summary; never leave `checks.sh` empty.
3. Write at least 3 eval cases first (see `evals/_template/cases.md`): happy path, edge case, and a case that must NOT trigger the skill.
4. Write the skill to satisfy the cases; run the cases and record scores in `evals/<skill-name>/scores.md` (date, skill version, pass rate, notes).
4a. Run `checks.sh` (this skill's own checks; it runs `verify-skill.sh` on every building-block skill) and `scripts/verify-skill.sh .github/plugins/<plugin>/skills/<skill-name>`; it must print no FAIL lines.
5. For a change to an existing skill: follow "Modifying an existing building-block skill" below.
6. Add the plugin to `.github/plugin/marketplace.json` if new, bump the version, update `CHANGELOG.md`.
6a. **Update the diagram** (standard 11): in `docs/building-blocks.md` add the node, its `click` link and its dependency arrows (which blocks does it consume, which consume it), create `docs/building-blocks/<short-name>.md`, and add a one-line note on the new relationships under the diagram.
7. Verify: `copilot plugin marketplace browse bjhartin-agentic` lists it; commit and push.

## Modifying an existing building-block skill

Use this path for every change to an existing skill (new requirement, fix, rename).

1. **Baseline:** run the skill's `checks.sh` and its eval cases; note the pass rate in `evals/<skill>/scores.md` before editing.
2. **Ask (batched with other open questions):** for the new requirement, which `test_*` should enforce it in `checks.sh` and which eval case should cover it? Propose concrete ones; the user accepts, edits or defers.
3. **Trace the requirement:** write it in `CHANGELOG.md` with the check name and eval case that cover it (`requirement -> test_x -> eval case N`). A requirement with neither check nor eval needs a stated reason.
4. Make the change in `SKILL.md`, `checks.sh` (add or extend a `test_*`, with its `tests/bad/<test_name>/` overlay; a skill without `tests/` gets them now) and `cases.md`.
5. **Verify:** re-run `checks.sh`, `verify-skill.sh` and the evals. Accept only if the pass rate holds or improves; otherwise iterate or revert.
6. Bump the plugin version, update `CHANGELOG.md`, record the new score row.
6a. **Update the diagram:** if the change adds, removes or changes what the block depends on or feeds, update its arrows (and link) in `docs/building-blocks.md`; when a block is retired, remove its node, arrows, `click` line and doc.
6b. **Label the PR:** the PR that changes a skill carries one `skill:<skill-name>` label per skill it touches (create it with `gh label create`; `bb-propose.sh` does the same for issues). Self-improvement issues already carry `skill-improvement` plus `skill:<skill-name>`. The block docs in `docs/building-blocks/` link to PRs and issues by these labels.
7. **When the change is to this meta skill's own standards:** run `checks.sh` here; fix every skill it flags (it lists them), each through this same procedure, before finishing.

## Output checklist

- [ ] `SKILL.md` meets the standards above
- [ ] Name starts with `building-block-`; description names create/modify/delete
- [ ] `checks.sh` in the skill folder, referenced by SKILL.md, `verify-skill.sh` clean
- [ ] Start/finish `bb-log.sh` steps present, one `trace_guid` per run
- [ ] Run-discipline paragraph present before the procedure
- [ ] Last step is the required retrospective (after the finish log), pointing to `retrospective.md`, and the final message ends with a `Retrospective:` line
- [ ] `evals/<skill-name>/cases.md` has >= 3 cases including a negative
- [ ] `evals/<skill-name>/scores.md` has a baseline and latest score
- [ ] Node, `click` link, dependency arrows and block doc present in `docs/building-blocks.md`
- [ ] Version bumped, `CHANGELOG.md` updated, marketplace entry present
