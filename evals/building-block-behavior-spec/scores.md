# Scores: building-block-behavior-spec

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-07 | 0.1.0 | checks 8/8 on an orders spec (4 cucumber checks added after: positive 4/4, negative 3/3 on the structural ones); evals 1-5 not yet run by an agent | Baseline. Negative tests: two Features, untagged scenario, two Whens, duplicate name, `POST /orders` and `returns 400` steps, a tag naming no operation, and a contract operation without a scenario each fail the matching check. |
| 2026-12-08 | 0.1.0 | checks 12/12 (agent run 628ba943, PR #31) | Findings: start log written after all files (duration meaningless), `checks.sh ""` called first, retrospective skipped, global `unbound` world. Fixed in 0.1.1 (run discipline, required retrospective, acquire/After check 13/13; negative without After fails). Re-run pending. |
| 2026-12-08 | 0.1.2 | checks 14/14 on main; negative (a broken scenario) fails `test_feature_tests_pass_once_the_world_is_bound`; eval 7 added, not yet run by an agent | `checks.sh` now runs `sbt test` and, once a `*HttpWorld.scala` exists, every feature scenario. The unbound branch (no HttpWorld) is untested. |
| 2026-12-08 | 0.1.1 | checks 13/13; eval 6 (run discipline) pass (agent run 1097dc71, #34) | Pane run adding the 409 shipped-order scenario. Start log first, no failed checks, finish once, `Retrospective:` line present, 62s in Datadog. Agent also extended `Outcome`, steps and the HTTP world; `scala-lint.sh` clean. Retrospective: none. Scenario wording "the order is already shipped" stays domain-level. |
