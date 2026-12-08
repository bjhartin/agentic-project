# Scores: building-block-openapi-contract

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-06 | 0.1.0 | 0/1 run | Eval 1: skill invoked, 2 logs shared trace_guid, but a duplicate finish was logged and user was root. Drove building-block-skill 0.3.0. Evals 2-4 not run. |
| 2026-12-07 | 0.6.0 | checks 11/11; evals 1-6 not yet run by an agent | Added typing checks (uuid ids, date-time *At, number formats); negative test: untyped id/createdAt/number each FAIL. |
| 2026-12-07 | 0.7.0 | eval 7 not yet run by an agent | Constraints-in-contract guidance. |
| 2026-12-07 | 0.7.0 | eval 7: pass (1/1) | Agent run (trace 17571c60): named CurrencyCode/Amount via $ref, shippedAt, x-scala-validated Order with rule in description; checks 12/12 first try, 16s. Gap: finish log never reached Datadog (HTTP 000, detached send has no retry). |
| 2026-12-08 | 0.7.1 | guidance only; eval 8 not yet run by an agent | #32: run-discipline paragraph, required retrospective line; `verify-skill.sh` clean. |
| 2026-12-08 | 0.8.0 | checks 12/12; negatives verified (required header, default outside enum); eval 9 not yet run by an agent | Integer-major endpoint versioning with a default. |
