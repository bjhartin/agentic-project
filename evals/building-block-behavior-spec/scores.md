# Scores: building-block-behavior-spec

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-07 | 0.1.0 | checks 8/8 on an orders spec (4 cucumber checks added after: positive 4/4, negative 3/3 on the structural ones); evals 1-5 not yet run by an agent | Baseline. Negative tests: two Features, untagged scenario, two Whens, duplicate name, `POST /orders` and `returns 400` steps, a tag naming no operation, and a contract operation without a scenario each fail the matching check. |
