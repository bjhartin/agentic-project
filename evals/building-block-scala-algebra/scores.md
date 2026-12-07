# Scores: building-block-scala-algebra

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-07 | 0.1.0 | evals 1-3 not yet run by an agent | Baseline: checks 9/9 green against a hand-written orders algebra (removed from the repo so the skill can generate it in a session). |
| 2026-12-07 | 0.2.0 | snippet check green; negative: unused import in snippet failed it; eval 4 not yet run by an agent | Issue #16: orders algebra run had 4 compile-fix loops before first checks.sh. |
| 2026-12-07 | 0.3.0 | eval 5 not yet run by an agent | Guidance from review of the first generated orders algebra. |
| 2026-12-07 | 0.3.1 | check fix; eval 6 not yet run by an agent | #20: snippet check verified green with PropertyIO.scala present in the project. |
| 2026-12-07 | 0.3.2 | guidance only; eval 4 not yet run by an agent | #21: fixture case class over tuples in IO; Arbitraries valid by construction. |
