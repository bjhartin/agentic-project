# Scores: building-block-skill

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-06 | 0.2.0 | 1/5 (case 5 script check only; 3 partially: log delivered HTTP 202, not yet searched in Datadog) | Baseline; agent-run evals not yet automated |
| 2026-12-06 | 0.3.0 | cases 6 verified (guard, exit 3/4); 7 verified (user=bjhartin) | Manual runs in devcontainer |
| 2026-12-08 | 0.9.0 | case 9 verified: new checks FAIL on the 3 unretrofitted skills, PASS after retrofit | #32 |
| 2026-12-17 | 0.11.0 | case 11 verified: meta check passes; fixture-less non-grandfathered skill fails; algebra passes | check fixtures; 0.10.0 (#64) assumed merged first |
