# Scores: building-block-skill

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-06 | 0.2.0 | 1/5 (case 5 script check only; 3 partially: log delivered HTTP 202, not yet searched in Datadog) | Baseline; agent-run evals not yet automated |
| 2026-12-06 | 0.3.0 | cases 6 verified (guard, exit 3/4); 7 verified (user=bjhartin) | Manual runs in devcontainer |
| 2026-12-08 | 0.9.0 | case 9 verified: new checks FAIL on the 3 unretrofitted skills, PASS after retrofit | #32 |
| 2026-12-17 | 0.11.0 | case 11 verified: meta check passes; fixture-less non-grandfathered skill fails; algebra passes | check fixtures |
| 2026-12-12 | 0.12.0 | case 12 applied by hand: labels created and applied to all existing skill PRs (e.g. behavior-spec: 30, 31, 63) | #64; not yet exercised by an agent |
| 2027-01-02 | 0.13.0 | 13/13 checks (baseline 12/12); case 13 verified: all 5 skills print the diagram PASS lines, fixtures flag missing node/link/doc/arrow | diagram standard |
