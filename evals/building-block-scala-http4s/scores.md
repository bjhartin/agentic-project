# Scores: building-block-scala-http4s

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2026-12-08 | 0.1.0 | eval 1: pass (1/1); evals 2-5 not yet run by an agent | First agent run (trace ec7d93ea, pane): routes, app, spec and HTTP world built from the skill alone; checks 11/11 after 1 verification-failed (the `without endpoint_version` test name was not stated in SKILL.md; fixed, issue #58); cucumber features pass against the app; ~7 min. Datadog lifecycle: started, verification-failed, finished. Eval 6 partially verified (lifecycle and retrospective line yes; first-tool-call order not checked). |
