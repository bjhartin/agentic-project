# building-block-behavior-spec

States what the service does, in domain language, before any contract or code exists. Scenarios are Gherkin `.feature` files under `specs/features/<service>/`, each tagged `@op:<operationId>`, and they run as cucumber-scala tests against the app. The spec drives the contract and the algebra.

- [Skill definition](../../.github/plugins/building-blocks/skills/building-block-behavior-spec/SKILL.md)
- [Verification (checks.sh)](../../.github/plugins/building-blocks/skills/building-block-behavior-spec/checks.sh)
- [Executions (Datadog)](https://app.datadoghq.com/logs?query=%40skill%3Abuilding-block-behavior-spec&from_ts=1793509200000&live=true)
- [Evals](../../evals/building-block-behavior-spec/cases.md) and [scores](../../evals/building-block-behavior-spec/scores.md)
- [Changelog](../../.github/plugins/building-blocks/skills/building-block-behavior-spec/CHANGELOG.md)
- [Pull requests (open and closed)](https://github.com/bjhartin/agentic-project/pulls?q=is%3Apr+label%3Askill%3Abuilding-block-behavior-spec)
- [Self-improvement issues (open and closed)](https://github.com/bjhartin/agentic-project/issues?q=is%3Aissue+label%3Askill-improvement+label%3Askill%3Abuilding-block-behavior-spec)
