#!/usr/bin/env bash
# File a skill-improvement proposal from a retrospective as a GitHub issue. Never blocks the run: if GitHub is
# unreachable it prints the proposal (stdout, "NOT FILED") so it can go in the final message instead.
# Usage:
#   bb-propose.sh list    <skill-name>                          open proposals for the skill: "#N title"
#   bb-propose.sh file    <skill-name> <trace_guid> "<title>"   body (markdown) on stdin; new issue, or a comment on an open
#                                                               issue with the same title
#   bb-propose.sh comment <skill-name> <trace_guid> <number>    body on stdin; adds new evidence to an existing proposal
# Issues go to the repo that owns the skills (BB_ISSUES_REPO, default bjhartin/agentic-project), not the current repo,
# because skills run in other repos once promoted. The repo is public: no secrets in the body. To have a proposal
# worked, assign the issue to Copilot.
set -u
repo=${BB_ISSUES_REPO:-bjhartin/agentic-project}
mode=${1:-}; skill=${2:-}
usage() { sed -n '2,/^set -u/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//' >&2; exit 2; }
case "$mode" in list|file|comment) ;; *) usage;; esac
case "$skill" in building-block-*) ;; *) echo "skill name must start with building-block-" >&2; exit 2;; esac

if [ -z "${GH_TOKEN:-}${GITHUB_TOKEN:-}" ]; then
  root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
  [ -s "$root/secrets/gh_token" ] && { GH_TOKEN=$(cat "$root/secrets/gh_token"); export GH_TOKEN; }
fi

not_filed() { echo "NOT FILED ($1)"; [ -z "${title:-}" ] || echo "Title: $title"; echo "$body"; exit 0; }

if [ "$mode" = list ]; then
  gh issue list --repo "$repo" --label "skill:$skill" --state open --limit 100 --json number,title \
    --jq '.[] | "#\(.number) \(.title)"' 2>/dev/null || echo "(could not list proposals)"
  exit 0
fi

trace=${3:?trace_guid}; arg=${4:?title or issue number}
body=$(cat)
branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown); user=${BB_USER:-$(git config user.name 2>/dev/null || echo unknown)}
footer=$'\n\n---\n'"Filed by the retrospective of run \`$trace\` (skill \`$skill\`, branch \`$branch\`, user \`$user\`). To have this worked, assign the issue to Copilot; follow the building-block-skill procedure (baseline, check, eval, version bump, changelog)."
body="$body$footer"

if [ "$mode" = comment ]; then
  gh issue comment "$arg" --repo "$repo" --body "$body" >/dev/null 2>&1 && echo "commented #$arg" || { title="comment on #$arg"; not_filed "gh failed"; }
  exit 0
fi

title=$arg
norm() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -s ' '; }
existing=$(gh issue list --repo "$repo" --label "skill:$skill" --state open --limit 100 --json number,title 2>/dev/null) || not_filed "gh list failed"
n=$(printf '%s' "$existing" | jq -r --arg t "$(norm "$title")" '[.[] | select((.title | ascii_downcase) == $t) | .number][0] // empty' 2>/dev/null)
if [ -n "$n" ]; then
  gh issue comment "$n" --repo "$repo" --body "$body" >/dev/null 2>&1 && echo "commented #$n (same title already open)" || not_filed "gh failed"
  exit 0
fi
gh label create skill-improvement --repo "$repo" --color 0e8a16 --description "Retrospective proposal to improve a building-block skill" --force >/dev/null 2>&1
gh label create "skill:$skill" --repo "$repo" --color c5def5 --force >/dev/null 2>&1
url=$(gh issue create --repo "$repo" --title "$title" --body "$body" --label skill-improvement --label "skill:$skill" 2>/dev/null) || not_filed "gh failed"
echo "filed $url"
