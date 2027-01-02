#!/usr/bin/env bash
# Run a command in the dev container (default: copilot), from the main checkout or any worktree under .worktrees/.
# Usage: scripts/dev.sh [--recreate|--refresh|-h|--help] [cmd...]   (default cmd: copilot)
#   --refresh   re-run the start-up work (Datadog key check, gh token, git identity) even if the container is running
#   --recreate  rebuild the container (host only)
#   -h, --help  print this text and exit; does no docker, devcontainer or network work
# One container serves the main checkout and every worktree (they all live inside the main repo's mount), so a new
# worktree builds nothing and starts nothing: the command just runs with its working directory mapped.
# Warm path (container running) is a single `docker exec`. Start-up work (Datadog key check, gh token, git identity,
# `devcontainer up`) runs only when the container is not running, or with --refresh; --recreate (host only) rebuilds it.
# Secrets live in the gitignored .env (read here and by scripts per call). AWS: every command except the `copilot` agent
# gets short-lived SSO credentials from scripts/aws-env.sh (host login), passed by name as environment only; no key file
# is read, mounted or printed. `aws` and `terraform` fail fast when not logged in; other commands just run without them.
set -euo pipefail

case "${1:-}" in -h|--help) sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p}' "$0"; exit 0 ;; esac

script_root=$(cd "$(dirname "$0")/.." && pwd -P)
root=${script_root%%/.worktrees/*}
cr=/workspaces/$(basename "$root")
rel=${PWD#"$root"}; [ "$rel" != "$PWD" ] || rel=""
wt_rel=""; name=""
case "$rel" in /.worktrees/*) name=${rel#/.worktrees/}; name=${name%%/*}; wt_rel=/.worktrees/$name ;; esac
workdir=$cr$rel; wt=$cr$wt_rel

if [ -f "$root/.env" ]; then set -a; . "$root/.env"; set +a; fi

# A worktree's .git file holds a host path, so point git at the mapped locations instead (inherited overrides are dropped).
unset GIT_DIR GIT_WORK_TREE
if [ -n "$name" ] && [ -f "$root/$wt_rel/.git" ]; then
  read -r _ gitdir < "$root/$wt_rel/.git"
  export GIT_DIR="$cr/.git/worktrees/${gitdir##*/}" GIT_WORK_TREE="$wt"
fi

mode=""
case "${1:-}" in --recreate|--refresh) mode=${1#--}; shift ;; esac
[ $# -gt 0 ] || set -- copilot

# Drops an empty AWS_PROFILE and any inherited scripts/bin (else the main and worktree copilot wrappers call each other).
inner='wt=$1; shift; unset AWS_PROFILE
PATH=$(printf %s "$PATH" | tr ":" "\n" | grep -vE "/scripts/bin$" | paste -sd:); export PATH="$wt/scripts/bin:$PATH"
exec "$@"'

# Already inside the container: the same environment, without docker (credentials only arrive from the host).
if [ -f /.dockerenv ]; then
  [ "$mode" != recreate ] || { echo "--recreate must be run on the host; the container can't recreate itself." >&2; exit 1; }
  exec bash -c "$inner" _ "$wt" "$@"
fi

# Short-lived credentials for everything except the agent; the values stay in this process's environment and reach the
# container by name (`docker exec -e NAME`), never in argv, a file or the image.
aws_env=()
if [ "${1##*/}" != copilot ]; then
  case "${1##*/}" in
    aws|terraform) creds=$("$script_root/scripts/aws-env.sh") || exit 1 ;;
    *) creds=$(AWS_ENV_QUIET=1 "$script_root/scripts/aws-env.sh" 2>/dev/null) || creds="" ;;
  esac
  if [ -n "$creds" ]; then
    eval "$creds"
    while read -r _ kv; do aws_env+=(-e "${kv%%=*}"); done <<<"$creds"
  fi
fi

container_running() { [ -n "$(docker ps -q --filter "label=devcontainer.local_folder=$root")" ]; }

if ! container_running || [ -n "$mode" ]; then
  for v in DD_API_KEY DD_APP_KEY; do
    [ -n "${!v:-}" ] || echo "note: $v is not set in .env (Datadog unavailable)" >&2
  done
  if [ -n "${DD_API_KEY:-}" ]; then
    if "$script_root/scripts/require-network.sh" 2>/dev/null; then
      code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 -H "DD-API-KEY: $DD_API_KEY" \
        "https://api.${DD_SITE:-datadoghq.com}/api/v1/validate" || true)
      [ "$code" = 200 ] || echo "warning: Datadog API key validation returned HTTP $code (check DD_API_KEY/DD_SITE in .env)" >&2
    else
      echo "offline: skipped Datadog key validation" >&2
    fi
  fi
  # The host's GitHub login lives in the host keyring; hand its token to the container via the gitignored secrets/ dir.
  if [ -z "${GH_TOKEN:-}${COPILOT_GITHUB_TOKEN:-}" ] && command -v gh >/dev/null; then
    mkdir -p "$root/secrets" && (umask 077; gh auth token > "$root/secrets/gh_token" 2>/dev/null) || rm -f "$root/secrets/gh_token"
  fi
  up=(--workspace-folder "$root"); [ "$mode" != recreate ] || up+=(--remove-existing-container)
  devcontainer up "${up[@]}" >/dev/null
  n=$(env -u GIT_DIR -u GIT_WORK_TREE git -C "$root" config user.name || true)
  e=$(env -u GIT_DIR -u GIT_WORK_TREE git -C "$root" config user.email || true)
  [ -z "$n" ] || devcontainer exec --workspace-folder "$root" git config --global user.name "$n"
  [ -z "$e" ] || devcontainer exec --workspace-folder "$root" git config --global user.email "$e"
fi

tty=(); [ -t 0 ] && [ -t 1 ] && tty=(-t)
exec docker exec -i "${tty[@]}" -w "$workdir" -e GIT_DIR -e GIT_WORK_TREE "${aws_env[@]}" \
  "$(docker ps -q --filter "label=devcontainer.local_folder=$root")" bash -c "$inner" _ "$wt" "$@"
