#!/usr/bin/env bash
# Summarise evals/<skill>/runs.jsonl per case: runs, pass rate, wall time, credits, run discipline.
#   scripts/eval-report.sh [skill]      (all skills when omitted)
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
files=("$root"/evals/${1:-*}/runs.jsonl)
[ -e "${files[0]}" ] || { echo "eval-report: no runs.jsonl found" >&2; exit 1; }

jq -rs '
  def pct(p): sort | if length == 0 then null else .[ (((length - 1) * p) | floor) ] end;
  def rate(f): (map(select(f)) | length) as $n | "\($n)/\(length)";
  group_by([.skill, .case])[]
  | "\(.[0].skill) case \(.[0].case): runs=\(length) pass=\(rate(.passed))"
    + " wall_s median=\(map(.wall_s) | pct(0.5)) p90=\(map(.wall_s) | pct(0.9))"
    + " credits median=\(map(.ai_credits) | pct(0.5)) p90=\(map(.ai_credits) | pct(0.9))"
    + " | skill_loaded=\(rate(.discipline.skill_loaded)) start_first=\(rate(.discipline.start_before_writes))"
    + " one_finish=\(rate(.discipline.finishes == 1)) retro=\(rate(.discipline.retrospective))"
    + " | checks_green=\(rate(.checks_green == true)) checks_gap=\(rate(.checks_gap == true))"
' "${files[@]}"
