#!/usr/bin/env bash
# Run one eval case N times, each in a clean sandbox, and append one JSON line per run to
# evals/<skill>/runs.jsonl.
#   scripts/eval-run.sh <skill> <case> [runs=1]      (run inside the dev container)
# A run: copy the working tree to /tmp/eval/<id>/repo (skills copied to .github/skills so the agent must
# discover them by description), apply the case's `remove` list, run `copilot -p <prompt>` headless,
# then judge with the case's `oracle` commands (independent of the skill's own checks.sh) and
# extract run-discipline, time and credits from the session event stream.
# Cost: roughly 10-50 AI credits per run. Needs GH_TOKEN or secrets/gh_token.
set -uo pipefail

skill=${1:?usage: eval-run.sh <skill> <case> [runs]}; case_id=${2:?case number}; runs=${3:-1}
root=$(cd "$(dirname "$0")/.." && pwd)
case_file="$root/evals/$skill/cases/$case_id.yaml"
[ -f "$case_file" ] || { echo "eval-run: no such case $case_file" >&2; exit 2; }
[ -e /.dockerenv ] || { echo "eval-run: run inside the dev container (scripts/dev.sh from the main checkout)" >&2; exit 2; }

if [ -z "${GH_TOKEN:-}" ]; then
  for f in "$root/secrets/gh_token" "$root/../../secrets/gh_token"; do [ -f "$f" ] && GH_TOKEN=$(cat "$f") && break; done
fi
[ -n "${GH_TOKEN:-}" ] || { echo "eval-run: no GH_TOKEN and no secrets/gh_token" >&2; exit 2; }
export GH_TOKEN

prompt=$(yq -r '.prompt' "$case_file")
timeout_s=${EVAL_TIMEOUT_S:-1800}
sha=${EVAL_SHA:-$(git -C "$root" rev-parse --short HEAD 2>/dev/null || echo unknown)}  # git fails in container worktrees: pass EVAL_SHA
dirty=$(git -C "$root" status --porcelain 2>/dev/null | grep -q . && echo true || echo false)
runs_file="$root/evals/$skill/runs.jsonl"
[ -z "${EVAL_NO_AGENT:-}" ] || runs_file=/tmp/eval-controls.jsonl  # controls never pollute the real history

for i in $(seq 1 "$runs"); do
  id="$(date +%Y%m%d-%H%M%S)-$skill-$case_id-$i"
  work=/tmp/eval/$id; sandbox=$work/repo
  mkdir -p "$sandbox"
  echo "== run $i/$runs ($id)" >&2

  tar -C "$root" --exclude=.git --exclude=target --exclude=project/target --exclude=.bsp --exclude=.worktrees \
      --exclude=.env --exclude=.env.* --exclude=secrets --exclude=evals/'*'/runs.jsonl -cf - . | tar -C "$sandbox" -xf -
  rm -f "$sandbox/.github/copilot/settings.json"  # skills come only from .github/skills below
  mkdir -p "$sandbox/.github/skills"
  cp -r "$root"/.github/plugins/*/skills/* "$sandbox/.github/skills/"
  [ -n "${EVAL_KEEP_ALL:-}" ] || while IFS= read -r p; do [ -n "$p" ] && rm -rf "${sandbox:?}/$p"; done < <(yq -r '.remove[]?' "$case_file")
  git -C "$sandbox" init -q && git -C "$sandbox" add -A >/dev/null \
    && git -C "$sandbox" -c user.email=eval@x -c user.name=eval commit -qm fixture

  export BB_STATE_DIR=$work/bb-state DD_API_KEY=; mkdir -p "$BB_STATE_DIR"
  t0=$(date +%s)
  if [ -n "${EVAL_NO_AGENT:-}" ]; then  # oracle controls: judge the fixture (or full repo with EVAL_KEEP_ALL) without an agent
    echo '{}' >"$work/usage.json"; : >"$work/events.jsonl"; agent_rc=0
  else
    (cd "$sandbox" && timeout "$timeout_s" copilot -p "$prompt" --allow-all --output-format json \
        --usage-output-file "$work/usage.json" --share "$work/transcript.md" \
        >"$work/events.jsonl" 2>"$work/stderr.txt")
    agent_rc=$?
  fi
  wall_s=$(( $(date +%s) - t0 ))

  oracle='{}'; passed=true
  while IFS=$'\t' read -r name cmd; do
    [ -n "$name" ] || continue
    (cd "$sandbox" && bash -c "$cmd") >"$work/oracle-$name.log" 2>&1; rc=$?
    [ "$rc" -eq 0 ] || passed=false
    oracle=$(jq -c --arg n "$name" --argjson ok "$([ "$rc" -eq 0 ] && echo true || echo false)" '.[$n]=$ok' <<<"$oracle")
  done < <(yq -r '.oracle[] | [.name, .run] | @tsv' "$case_file")
  [ "$agent_rc" -eq 0 ] || passed=false

  # The skill's own checks.sh, run by us on the final tree (not the agent's claim); disagreement with the oracle means a gap in one of them.
  checks_sh=$(ls "$sandbox"/.github/plugins/*/skills/"$skill"/checks.sh 2>/dev/null | head -1)
  checks_green=null
  if [ -n "$checks_sh" ] && [ -z "${EVAL_NO_AGENT:-}" ]; then
    cstate=$work/checks-state; mkdir -p "$cstate"
    ctrace=$(cd "$sandbox" && BB_STATE_DIR=$cstate .github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh start "$skill" "eval checks" 2>/dev/null)
    (cd "$sandbox" && BB_STATE_DIR=$cstate "$checks_sh" "$ctrace") >"$work/checks.log" 2>&1 && checks_green=true || checks_green=false
  fi
  jq -c -s --arg ts "$(date -u +%FT%TZ)" --arg id "$id" --arg skill "$skill" --argjson case "$case_id" \
    --arg sha "$sha" --argjson dirty "$dirty" --argjson wall "$wall_s" --argjson rc "$agent_rc" \
    --argjson passed "$passed" --argjson oracle "$oracle" --argjson checks_green "$checks_green" --slurpfile usage "$work/usage.json" \
    --argjson starts "$(find "$BB_STATE_DIR" -name 'bb-*.started' | wc -l)" \
    --argjson finishes "$(find "$BB_STATE_DIR" -name 'bb-*.finished' | wc -l)" '
    def cmds: [ .[] | select(.type=="tool.execution_start") | .data ];
    def bash_cmds: [ cmds[] | select(.toolName=="bash") | .arguments.command // "" ];
    (cmds) as $tools
    | ([ $tools | to_entries[] | select(.value.toolName=="bash" and ((.value.arguments.command // "") | test("bb-log") and test("start"))) | .key ] | first) as $start_i
    | ([ $tools | to_entries[] | select(.value.toolName=="create" or .value.toolName=="edit" or (.value.toolName=="bash" and ((.value.arguments.command // "") | test("<<|sed -i|\\btee\\b")))) | .key ] | first) as $write_i
    | ([ .[] | select(.type=="assistant.message") | .data.content // "" ] | last // "") as $last
    | {ts: $ts, id: $id, skill: $skill, case: $case, sha: $sha, dirty: $dirty,
       passed: $passed, oracle: $oracle, checks_green: $checks_green,
       checks_gap: ($checks_green == true and $passed == false), agent_rc: $rc, wall_s: $wall,
       ai_credits: ((($usage[0].totalNanoAiu // 0) / 1e9) * 100 | round / 100),
       model: ($usage[0].currentModel // null),
       tool_calls: ($tools | length),
       discipline: {
         skill_loaded: ([ $tools[] | select(.toolName=="skill" and ((.arguments.skill // "") == $skill)) ] | length > 0),
         start_before_writes: ($start_i != null and ($write_i == null or $start_i < $write_i)),
         starts: $starts,
         finishes: $finishes,
         checks_runs: ([ bash_cmds[] | select(test("checks\\.sh")) ] | length),
         retrospective: ($last | test("Retrospective:"))
       }}' "$work/events.jsonl" >>"$runs_file"
  tail -1 "$runs_file" >&2
  echo "   artifacts: $work" >&2
done
