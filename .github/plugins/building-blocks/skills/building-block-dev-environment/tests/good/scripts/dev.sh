#!/usr/bin/env bash
# Run a command in the dev container.
# Usage: scripts/dev.sh [--recreate|--refresh|-h|--help] [cmd...]
#   --refresh   re-run start-up work
#   --recreate  rebuild the container
set -euo pipefail
case "${1:-}" in -h|--help) sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p}' "$0"; exit 0 ;; esac
root=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
container_running() { docker ps -q --filter "label=devcontainer.local_folder=$root" | grep -q .; }

if ! container_running; then
  scripts/require-network.sh || true
  curl -s -o /dev/null --max-time 3 -H "DD-API-KEY: ${DD_API_KEY:-}" "https://api.datadoghq.com/api/v1/validate" || true
  gh auth token > "$root/secrets/gh_token" || true
  git config --global user.name x
  devcontainer up --workspace-folder "$root" >/dev/null
fi

export GIT_DIR="/workspaces/x/.git/worktrees/w" GIT_WORK_TREE="/workspaces/x"
inner='unset AWS_PROFILE; exec "$@"'
aws_env=()
if [ "${1##*/}" != copilot ]; then
  creds=$(scripts/aws-env.sh) || exit 1
  eval "$creds"
  while read -r _ kv; do aws_env+=(-e "${kv%%=*}"); done <<<"$creds"
fi
exec docker exec -e GIT_DIR -e GIT_WORK_TREE "${aws_env[@]}" "$(docker ps -q --filter "label=devcontainer.local_folder=$root")" bash -c "$inner" _ "$@"
