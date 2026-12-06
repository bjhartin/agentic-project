---
name: building-block-skill
description: Create or change a building-block skill (a skill that produces foundational software pieces such as contracts, endpoints, tests, or infra roots). Use whenever adding, editing, splitting, or retiring any such skill; enforces repo standards for structure, evals, measurement and versioning.
---

# Building-block skill

Use this to create or change any skill that generates foundational building blocks. Do not hand-write those skills.

## Standards every building-block skill must meet

1. **Location:** `plugins/<plugin>/skills/<skill-name>/SKILL.md`; name is kebab-case, verb-noun (`create-contract`), matches the folder. Registered in `.github/plugin/marketplace.json` via its plugin.
2. **Frontmatter:** `name` and `description`. The description says what it builds and when to use it (trigger words), in one or two sentences.
3. **Single responsibility:** one building block per skill. Compose skills rather than growing one (e.g. an endpoint skill calls the contract skill).
4. **Deterministic procedure:** numbered steps, explicit inputs, explicit outputs (files created/changed), and a final verification step that runs a real command (e.g. `sbt test`, `terraform validate`).
5. **Stack conventions** are stated, not assumed: Scala 3, pure FP, cats-effect, sbt, munit-cats-effect; no side effects outside `IO`/`F[_]`; immutable ADTs.
6. **Defines done:** objective acceptance checks that an eval can assert.
7. **No secrets, no environment assumptions:** use the devcontainer; reference `docs/secrets.md` for credentials.
8. **Progressive detail:** keep SKILL.md short; put templates and examples in sibling files (`templates/`, `examples/`).
9. **Evals are mandatory** (see below). A skill without evals is not complete.
10. **Version:** `version` in the plugin's `plugin.json` is bumped on every change; changes are logged in the skill's `CHANGELOG.md`.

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
- [ ] `evals/<skill-name>/cases.md` has >= 3 cases including a negative
- [ ] `evals/<skill-name>/scores.md` has a baseline and latest score
- [ ] Version bumped, `CHANGELOG.md` updated, marketplace entry present
