# Skill evals

One folder per skill: `evals/<skill>/` with cases (prompt, expected properties), a recorded score history, and, for automated cases, machine-readable cases and run results.
Skills change only when scores hold or improve.

## Automated runs

- `evals/<skill>/cases/<n>.yaml`: prompt, `remove` (paths deleted from the working-tree copy to make the fixture), `oracle` (commands that must exit 0 afterwards; deliberately independent of the skill's own `checks.sh`).
- `scripts/eval-run.sh <skill> <case> [runs]` (inside the dev container): each run is a fresh sandbox copy of the working tree with the skills in `.github/skills/` (so the skill must be discovered by its description), one headless `copilot -p`, then the oracle. It appends one line per run to `evals/<skill>/runs.jsonl`: pass/fail per oracle item, wall time, AI credits, run discipline (skill loaded, start before first write, one start, one finish, retrospective line), and `checks_green` (the skill's `checks.sh`, run by the runner on the final tree). `checks_gap` is true when `checks.sh` is green but the oracle fails: a hole in one of them.
- The oracle is deliberately thin (work was done, full `sbt test`). Rules are not duplicated there: each rule check in a skill's `checks.sh` is unit-tested by its own `tests/good` and `tests/bad/<test_name>/` fixtures (`building-block-skill/scripts/check-fixtures.sh <skill-dir>`, no agent needed).
- `scripts/eval-report.sh [skill]`: pass rate, median and p90 time and credits, discipline rates per case.
- Oracle controls (no agent, no credits, results go to `/tmp/eval-controls.jsonl`): `EVAL_NO_AGENT=1` must fail on the bare fixture; `EVAL_NO_AGENT=1 EVAL_KEEP_ALL=1` must pass on the full repo. Run both when writing or changing a case.
- Cost: roughly 20-30 AI credits per run. Run sequentially so timings are not skewed. Set `EVAL_SHA` when running from a worktree (git does not work there inside the container).
- Datadog logging is off in sandboxes (`DD_API_KEY` empty, `.env` not copied), so eval runs do not pollute the real run history.
