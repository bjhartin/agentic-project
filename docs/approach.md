# Approach: measured, self-improving building-block skills

How this repo delivers foundational software building blocks (contracts, models, algebras, endpoints, tests) with agent skills that get better over time, and how we know they are.

## The idea

A **building-block skill** does one foundational job (e.g. "create or change an OpenAPI contract"). Three things make it more than a prompt:

1. **Checks** decide whether a run's output is acceptable, deterministically.
2. **Measurement** records how long each run took and how many failed verifications it needed.
3. **A retrospective** at the end of every run proposes improvements to the skill, which are applied through the same disciplined process, never ad hoc.

Skills compose into a chain; each owns one responsibility and hands a checked artifact to the next.

## The change loop: requirement, check, eval

Every change to a skill (new requirement, bug, wording) is traced three ways, in this order:

1. **Requirement** stated in the skill's `CHANGELOG.md`.
2. **Check**: a `test_*` function in the skill's `checks.sh` (bashunit) that fails when the requirement is not met. A requirement with no check needs a stated reason (e.g. guidance only).
3. **Eval case** in `evals/<skill>/cases.md`: a prompt, expected behavior, and which check proves it. Results go in `evals/<skill>/scores.md` (date, version, pass rate, notes).

Then bump the plugin version and publish through a PR. The meta skill `building-block-skill` enforces this (`verify-skill.sh` and its own `checks.sh` inspect every building-block skill). Skills are never edited ad hoc.

Rules for checks, learned the hard way:
- **Prefer the compiler and real commands over text scanning.** A missing `Validator` given is a compile error; the generated spec asserts every Arbitrary satisfies its validator. Use `yq`/file checks only for structure.
- **Test every check both ways:** green on good input, red on a deliberately broken one. A check that cannot fail is noise, and a buggy check is worse (issue #20: the snippet check collided with the project's own helper and failed good runs).
- Checks must be deterministic and side-effect free; gitleaks runs in every skill.

## Anatomy

- `.github/plugins/<plugin>/skills/<skill>/` holds `SKILL.md` (numbered, deterministic procedure), `checks.sh`, `CHANGELOG.md`, optional `templates/`.
- Plugins (`skill-authoring`, `building-blocks`) are listed in `.github/plugin/marketplace.json`; the version in `plugin.json` is bumped on every change so consumers pick it up.
- `evals/<skill>/` has cases and scores. `codegen/` and `build.sbt` hold generation wiring the skills drive (not yet inside the plugins, so the plugins are not portable yet).

## Measurement

Each run logs to Datadog through `scripts/bb-log.sh` with a per-run `trace_guid`: one `start`, a `verification-failed` per failed `checks.sh` run (logged by `run-checks.sh`, never by hand), one `finish` (`finished` or `failed`). Fields include skill, repo, branch, PR, user, `attempt`, `duration_ms` and `loops`.

- Log-based metrics (`bb.skill.run.count`, `.run.duration_ms`, `.run.loops`, `.verification_failed.count`) and the dashboard are Terraform in `infra/datadog/`. `scripts/bb-report.sh` and `scripts/dd-search.sh` query from the command line.
- Copilot CLI also emits OpenTelemetry traces (tokens, tools, cost), joined by session.
- Delivery retries on transient network failure (a lost finish line silently undercuts the metrics); problems go to `bb-log.errors` and never block the skill.
- Known limits: `loops` counts only `checks.sh` failures, so compile-fix loops before the first check are invisible; the retrospective and pre-start reading are excluded from `duration_ms` by design. For a deeper look, read the agent session's event log and compare it to the logged times.

## Self-improvement

Every skill ends with a retrospective after the finish log: the agent looks for redone work, parallelizable steps, unbatched questions, avoidable loops, slow or weak checks, ambiguous instructions and missing evals. It files each finding as a GitHub issue (`scripts/bb-propose.sh`, deduplicated by title), never waits and never asks. The user approves an issue by assigning it to Copilot; the fix then goes through the change loop above.

Real examples: #16 (property-test helper pattern), #19 (named primitive schemas lost by the generator), #21 (tuple destructuring in `IO`), #23 (lost finish log).

## Granularity: start coarse, split on evidence

We begin with a few high-level blocks and refine them over time. `building-block-scala-models` today bundles models, circe codecs and Arbitraries; codec and Arbitrary are expected to become blocks of their own. The same applies to the chain below.

Split a block when the measurements and retrospectives say so, not up front:
- its checks fall into clusters that fail and change independently (e.g. codec round-trip vs Arbitrary sampling);
- its runs show distinct phases with their own loops or time;
- retrospective issues keep landing on one part of it;
- other skills need to call just that part (standard 3: compose skills rather than growing one).

A split is itself a change through the loop above: the checks and evals move with the responsibility, the old skill's CHANGELOG records the hand-off, and plugin versions are bumped.

## Using the chain

The skills form a chain, each handing a checked artifact on:

contract (OpenAPI) -> models, codecs, Arbitraries -> algebra -> fake -> endpoint -> property tests (fake and endpoint are still to do).

Design principle: **each rule lives in exactly one place, and illegal states are made unrepresentable where a type can do it.** Single-field constraints become opaque types that fail at decode; `oneOf` becomes an enum; payload-wide cross-field rules are a hand-written `Validator` marked by `x-scala-validated`; state-dependent rules belong in the algebra as structured errors. A skill that finds a rule outside its layer is wrong, not the layer.

## Working method

- One PR per concern, squash-merged by the user, always from a branch in a git worktree under `.worktrees/`.
- **Build, then run, then evaluate:** write or change a skill with the meta skill; run it in a real session (a second terminal pane in a devcontainer); inspect the output, the logged run and the session trace; record scores; review the generated code and feed findings back as guidance and checks. Agent-written code is reviewed like any other.
- Agents invent things the contract does not say (an `AlreadyShipped` state rule appeared in one run). Skills state what is in scope and treat rules not in the contract as questions, not features.
- Parallelism is fine for independent skill changes in separate worktrees; the shared files (e.g. `plugin.json`) are bumped once afterwards to avoid conflicts.

## Open items

See `docs/handoff.md`: portable plugins, remaining skills, agent-run evals, a generator hook for named primitives (so the `prepareSpec` rewrite can go), and loops-as-iterations (PR #7).
