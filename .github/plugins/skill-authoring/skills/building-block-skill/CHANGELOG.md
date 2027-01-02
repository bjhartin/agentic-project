# Changelog

## 0.13.0
- New standard 11 and procedure steps 6a (create) / 6a (modify): every building-block skill is a node in the dependency diagram `docs/building-blocks.md` with a `click` link to its block doc and dependency arrows; creating, changing dependencies of, or retiring a block updates the diagram. Requirement -> check -> eval: `verify-skill.sh` diagram checks (node, resolving click link, at least one arrow; the meta skill is exempt; `DIAGRAM_DOC` overrides the path), tested by `test_diagram_requires_node_link_and_arrow` -> eval case 13. Whether the arrows are the *right* ones is a review matter, not checkable.

## 0.12.0
- Modify procedure step 6b (#64): PRs that change a skill carry a `skill:<skill-name>` label, so each block doc can list its PRs. Requirement -> check -> eval: no deterministic check (the label lives on GitHub, not in the repo) -> eval case 12, reviewed from the PR.

## 0.11.0
- New standard in 6b: checks are tested. Every rule check in `checks.sh` ships with a known-good tree and a known-bad overlay (`tests/good`, `tests/bad/<test_name>/`); `scripts/check-fixtures.sh` proves each passes on good and fails on bad, and flags missing, vacuous and stale fixtures. `checks.sh` honours `CHECK_ROOT`. Tool-only checks go in `tests/tool-delegated.txt`. Motivation: behavior-spec's checks passed 13/13 on broken scenarios (#61).
- Requirement -> check -> eval: bad-fixture rule -> `verify-skill.sh` fixture line (flagged per skill by `test_skill_verifies_*`; the five older skills are grandfathered by a list in `verify-skill.sh`) and `test_check_fixtures_flags_missing_and_vacuous_bad_fixtures` -> eval case 11. Template updated. Retrofitted: scala-algebra (the pilot).

## 0.9.0
- New standard 6d (#32): every SKILL.md carries the run-discipline paragraph (start log is the first tool call; start, checks, finish are separate commands; never `checks.sh` without a real trace), and the retrospective step is marked required with a final `Retrospective:` line. Found in behavior-spec run 628ba943.
- Requirement -> check -> eval: run-discipline paragraph, required retrospective and final line -> five new `verify-skill.sh` checks (flagged per skill by `test_skill_verifies_*`) -> eval case 9. Contract, models and algebra retrofitted (patch bumps).

## 0.8.1
- Fix (#23): `bb-log.sh` retries the Datadog POST up to 4 times (`BB_RETRY_DELAY`, default 3s; detached, so no cost to the skill) and logs one error only after the last attempt. Check: `test_log_delivery_retries_transient_failures` (fake curl: fails twice then succeeds; always fails).

## 0.8.0
- New standard 6c: every building-block skill ends with a retrospective step after the finish log (not logged, so not in `duration_ms`). The agent reviews the run for speed (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) and quality (ambiguous instructions, weak checks, missing evals) and proposes improvements to the user, never editing the skill itself; it says "no improvements identified" if none. Criteria and report format live once in `retrospective.md`.
- Requirement -> check -> eval: retrospective step present and after the finish log -> `verify-skill.sh` (flagged per skill by `test_skill_verifies_*`) -> eval case 8. Proposals are filed as issues by new `scripts/bb-propose.sh` (list, file with same-title dedupe, comment; never fails the run; `NOT FILED` fallback), checked by `test_propose_files_comments_and_never_blocks` and a `verify-skill.sh` check for `bb-propose.sh`.

## 0.7.0
- `bb-log.sh` is now non-blocking (~7 ms/call): PR lookup and the Datadog POST run detached (`setsid`); failures go to `$BB_STATE_DIR/bb-log.errors`. New measures: `timestamp` (event time), `elapsed_ms` on verification-failed, `duration_ms` and `loops` (failed verifications) on finished/failed lines.
- `scripts/bb-report.sh` answers: skill duration/loop percentiles (`skill-time`, `skill-loops`), time per PR (`pr <n>`), per-trace runs (`runs`). Needs DD_API_KEY and DD_APP_KEY.

## 0.6.0
- `checks.sh` now requires a valid trace_guid, no opt-out (`checks.sh <trace_guid> [targets]`) and logs `verification-failed` itself on every failing run via shared `scripts/run-checks.sh` (failing test names in `failing_checks`; task read from the start record with `-`). Skills no longer log failures by hand, so baseline failures are captured too. `verify-skill.sh` requires SKILL.md to pass `"$trace"` and checks.sh to use the launcher.
- `scripts/dev.sh` enables Copilot CLI OpenTelemetry to Datadog direct OTLP intake (traces: tokens, cost, tool calls, duration; service `copilot-cli`) and sets `BB_SESSION`; `bb-log.sh` adds `session`, matching the `bb.session` span attribute, to join semantic logs with traces. No Terraform needed to enable (API key only). OTLP metrics are configured but not yet seen arriving.
- Log statuses are now `started`, `verification-failed`, `finished`, `failed` (was `ok`/`error`). New `bb-log.sh verification-failed` line after every failed `checks.sh` run, with `attempt` and `failing_checks`. `verify-skill.sh` requires skills to log it; meta checks cover the lifecycle.

## 0.5.0
- Template `checks.sh` accepts target args (or CHECK_TARGETS). `scripts/dev.sh` runs the command directly when already in the container.
- `bb-log.sh` and `scripts/dd-search.sh` use `jq` instead of Python (the container has no Python, and we minimize languages).
- `checks.sh` is now a bashunit test file (`test_*` functions, colored output); it may call other scripts/tools but stays the single entry point. bashunit 0.53.0 added to the devcontainer. `verify-skill.sh` requires bashunit and `test_*` functions. Meta checks print one line per skill.

## 0.4.0
- Explicit procedure for modifying an existing skill: baseline, ask about check/eval for the new requirement, requirement->check->eval trace in the changelog, retrofit flagged skills.
- New skills: ask the user which checks to enforce (with suggestions) before writing `checks.sh`. `verify-skill.sh` now checks logging order/trace reuse, checks.sh presence/non-emptiness/integration.
- Every building-block skill must have one `checks.sh` in its folder (template in `templates/checks.sh`), run in the agentic loop before the finish log. Added `scripts/verify-skill.sh` to verify skill structure.

## 0.3.0
- bb-log.sh enforces one start/finish per trace (duplicate or unknown finish rejected); `user` comes from `BB_USER` (human) instead of the container user. Found by running building-block-openapi-contract eval 1.


## 0.2.0
- Enforce `building-block-` name prefix, create/modify/delete invocation, and mandatory Datadog start/finish logging with a per-run `trace_guid` (`scripts/bb-log.sh`).

## 0.1.0
- Initial standards and procedure.
