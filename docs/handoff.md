# Handoff: how we work here

For any session (human or agent) picking this repo up. Read `.github/copilot-instructions.md` first; this adds the working style and current state.

## Goal
A workbench for self-improving, measured Copilot "building-block" skills for Scala 3 pure-FP services (cats-effect, http4s, circe, sbt), on AWS and Datadog, developed in a devcontainer. Skills ship as plugins in the `bjhartin-agentic` marketplace (`.github/plugins/`): `skill-authoring` and `building-blocks`.

## Working agreements
- Confirm design choices before building; batch questions.
- Brief replies. Self-review answers before presenting them.
- Work on a branch in a git worktree under `.worktrees/` (gitignored); the main tree is shared with the user's own container session.
- Commit often. Never bulk-discard changes (no `git checkout .`).
- Push and open PRs as directed. The user says "merge N" per PR.
- IaC where possible. Repo scripts are Bash, jq and yq only.
- Host is NixOS with rootless docker; prefer devcontainer tooling over host config.
- Run `scripts/dev.sh` only from the main repo dir; use `/workspaces/agentic-project/.worktrees/<name>/...` paths inside the container.
- Secrets: `.env` and `secrets/` (never committed); gitleaks is a check in every skill.

## Building a skill
Follow `.github/plugins/skill-authoring/skills/building-block-skill/SKILL.md`: baseline, agree checks, write evals (`evals/<skill>/cases.md`, at least 3 including a must-not-trigger), checks (`checks.sh`, bashunit), SKILL.md, CHANGELOG, plugin version bump, marketplace entry. Each run logs via `bb-log.sh`, and ends with the retrospective, which files GitHub issues through `bb-propose.sh` (never waits, never asks).

Run checks: `run-checks.sh` needs a trace GUID. In a worktree git fails inside the container, so copy with `tar --exclude=.git --exclude=target`, then `git init` and commit in `/tmp/chk`. Use `SBT_TPOLECAT_CI=true` for sbt.

## Scala conventions agreed
- The OpenAPI contract (`contracts/openapi/`) is the source of truth. Ids are `format: uuid`, timestamps `date-time`; enums become Scala 3 enums.
- Models, circe `ConfiguredCodec`s and ScalaCheck Arbitraries are generated (openapi-generator, templates in `codegen/openapi/`); nothing generated is committed.
- Algebras are tagless-final traits, one per contract, one method per `operationId`, returning `F[Either[<Service>Error, B]]`. Errors are a Scala 3 enum. Interpreters are companion `apply[F[_]: MonadThrow ...]`. Storage is a separate `<Entity>Repository[F]` with an in-memory `Ref` version.
- Package `com.bjhartin.<service>` (generated code in `.models`).
- Tests: scalatest, scalacheck, cats-effect-testing. Fakes, not mocks.
- Build: sbt-tpolecat (strict) and WartRemover (no var, null, throw, return, casts, mutable collections).

## Skill chain
The approach and rationale are in `docs/approach.md`.
0. behavior spec (Gherkin, new; drives the contract; later executed with cucumber-scala, tables over hidden steps, a small `CucumberCodec` typeclass derived from circe plus `{uuid}`/`{now}` interpolation) 1. contract (done) 2. models/codecs/Arbitraries (done) 3. algebra (done) 4. fake 5. http4s endpoint (`building-block-scala-http4s`: routing, error to status mapping, the in-memory fake wired in the app, the cucumber world over HTTP; endpoint versions are integer majors, omitted header = default) 6. property tests.

## Open items
- Plugins are not yet portable: SKILL.md scripts use repo-relative paths, and `codegen/` templates and `build.sbt` wiring live outside the plugins.
- Agent-run evals not yet executed (contract 5/6, models, retrospective).
- Cloud agent may need `copilot-setup-steps.yml` (bashunit, redocly, yq, sbt, scalafmt).
- PR #7 (loops as iterations) on hold; dashboards and metrics unverified.
