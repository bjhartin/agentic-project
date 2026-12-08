# Scores: building-block-scala-models

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-07 | 0.1.0 | checks 6/6; evals 1-4 not yet run by an agent | Baseline for a new skill: checks.sh green on orders contract (after ids became uuid); negative test: string ids fail test_ids_are_uuids. |
| 2026-12-07 | 0.2.0 | eval 4 not yet run by an agent | Constrained types and validators guidance; templates to be implemented by running the skill. |
| 2026-12-07 | 0.2.0 | eval 4: pass with caveats (1/1) | Agent run (trace 188f1d4c): opaque types, Validator/Violation, validator-aware Arbitraries, OrderValidator + ValidatorSpec; checks 6/6 after 1 failed verification, 8m10s. The skill under-specified how named primitive schemas reach openapi-generator (agent added a yq prepareSpec rewrite in build.sbt) and the hand-written Arbitrary/Validator naming; filed as #19. Not verified: removing the Validator given fails compilation. |
| 2026-12-07 | 0.2.1 | checks 7/7 (see PR); eval 5 not yet run by an agent | New sampling check verified positive and negative (suchThat) in a devcontainer copy. |
| 2026-12-08 | 0.2.2 | guidance only; eval 6 not yet run by an agent | #32: run-discipline paragraph, required retrospective line; `verify-skill.sh` clean. |
