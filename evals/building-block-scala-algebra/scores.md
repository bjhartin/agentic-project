# Scores: building-block-scala-algebra

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-07 | 0.1.0 | evals 1-3 not yet run by an agent | Baseline: checks 9/9 green against a hand-written orders algebra (removed from the repo so the skill can generate it in a session). |
| 2026-12-07 | 0.2.0 | snippet check green; negative: unused import in snippet failed it; eval 4 not yet run by an agent | Issue #16: orders algebra run had 4 compile-fix loops before first checks.sh. |
| 2026-12-07 | 0.3.0 | eval 5 not yet run by an agent | Guidance from review of the first generated orders algebra. |
| 2026-12-07 | 0.3.0 | eval 5: pass on behavior, run logged failed (1/1) | Agent run (trace 854f5932): no payload validation in the interpreter, NotFound then state rule, structured errors, insert/update/remove with atomic update; 11/12 checks, 2m38s. The 12th, test_skill_test_helper_snippet_compiles, is a false failure (it collides with the project PropertyIO.scala; #20, a bug in this skill). Retrospective found #21. Watch: agent invented a state rule (AlreadyShipped) the contract does not state. |
| 2026-12-07 | 0.3.1 | check fix; eval 6 not yet run by an agent | #20: snippet check verified green with PropertyIO.scala present in the project. |
| 2026-12-07 | 0.3.2 | guidance only; eval 4 not yet run by an agent | #21: fixture case class over tuples in IO; Arbitraries valid by construction. |
| 2026-12-08 | 0.3.3 | guidance only; eval 7 not yet run by an agent | #32: run-discipline paragraph, required retrospective line; `verify-skill.sh` clean. |
| 2026-12-17 | 0.3.4 | eval 8 verified: 7 rule checks pass on good and fail on bad; mutated copy flagged | check fixtures (meta 0.11.0); no agent run needed |
