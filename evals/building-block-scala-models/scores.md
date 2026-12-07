# Scores: building-block-scala-models

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-07 | 0.1.0 | checks 6/6; evals 1-4 not yet run by an agent | Baseline for a new skill: checks.sh green on orders contract (after ids became uuid); negative test: string ids fail test_ids_are_uuids. |
| 2026-12-07 | 0.2.0 | eval 4 not yet run by an agent | Constrained types and validators guidance; templates to be implemented by running the skill. |
| 2026-12-07 | 0.2.1 | checks 7/7 (see PR); eval 5 not yet run by an agent | New sampling check verified positive and negative (suchThat) in a devcontainer copy. |
