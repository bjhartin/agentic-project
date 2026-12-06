# TODO

## Count loops as iterations, not retries

**Status:** on hold (decision pending).

### Problem

The `loops` value we log and report is the number of `verification-failed` events in a skill run. That is really
*retries*. A run that passes verification first time logs `loops=0`, so the passing cycle is not counted as a loop.

The usual meaning of "loop" is one iteration of the act-then-verify cycle:

| Run | Failures | `loops` today | `loops` proposed |
|---|---|---|---|
| Passes first time | 0 | 0 | 1 |
| One retry | 1 | 1 | 2 |
| Two retries | 2 | 2 | 3 |

Renaming the field to `retries` was rejected: it keeps the data but drops the "loops" concept we want to measure.

### Proposed change

`loops = verification-failed count + 1` for a finished run (every verify cycle counts, including the passing one).
Best value becomes 1; 0 never appears for a finished run.

Touch points:

- `plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh`: compute and log `loops`.
- `scripts/bb-report.sh`: `skill-loops` and `runs` reports (docs/labels).
- `infra/datadog/skill_metrics.tf` and `skill_dashboard.tf`: `bb.skill.run.loops` metric and dashboard widgets/titles.
- `plugins/skill-authoring/skills/building-block-skill/SKILL.md` and `CHANGELOG.md`: logging contract wording.
- `README.md` and `.github/copilot-instructions.md`: any mention of loops.
- Bump the `skill-authoring` plugin version (breaking change to a log field) and note it in the CHANGELOG.

### Open questions

- Older runs keep the old meaning (off by one). Leave as-is and note the cutover date in the CHANGELOG, or backfill? Logs
  are immutable and log-based metrics are not backfilled, so leaving as-is is the default.
- Should runs that end `failed` (never passed verification) count their attempts the same way?
