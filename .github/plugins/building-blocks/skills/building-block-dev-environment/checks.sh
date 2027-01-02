#!/usr/bin/env bash
# Quality gate for building-block-dev-environment (bashunit; colored output). Tools: bashunit, gitleaks; live checks need the container.
# Run: ./checks.sh <trace_guid>
cd "${CHECK_ROOT:-$(git rev-parse --show-toplevel)}" || exit 1 # CHECK_ROOT: fixture tree, see scripts/check-fixtures.sh
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then exec "$(git rev-parse --show-toplevel)/.github/plugins/skill-authoring/skills/building-block-skill/scripts/run-checks.sh" "$0" "$@"; fi
DC=.devcontainer/devcontainer.json; DF=.devcontainer/Dockerfile; DEV=scripts/dev.sh; TOOLS=scripts/install-tools.sh
CI=.github/workflows/copilot-setup-steps.yml
SELF=.github/plugins/building-blocks/skills/building-block-dev-environment/checks.sh
NET="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../.." && pwd)/scripts/require-network.sh"

# Live tests call this first: offline they cannot pass, so fail at once with one clear line instead of hanging.
function offline() {
  local msg; msg=$("$NET" 2>&1) && return 1
  assert_equals "online" "$msg" "no network"
  return 0
}

# Non-comment lines of a file (comments may mention forbidden words).
function active() { grep -vE '^[[:space:]]*(#|//)' "$1" 2>/dev/null; }
# Line number of the first non-comment line matching a pattern, empty if none.
function first_line() { active "$2" | grep -nE "$1" | head -1 | cut -d: -f1; }

function test_every_tool_download_is_pinned_to_an_explicit_version() {
  assert_equals "" "$(active $TOOLS | grep -n 'latest')" "install-tools.sh must not float on 'latest'; use a <TOOL>_VERSION pin"
  assert_equals "" "$(active $TOOLS | grep -E 'curl' | grep -E 'releases/download|releases\.hashicorp\.com|/dist/|awscli' | grep -vE '_VERSION[}/]')" "Every release download URL must contain a \${<TOOL>_VERSION}"
  local v missing=""
  for v in $(active $TOOLS | grep -oE '\$\{[A-Z0-9_]+_VERSION[}/]' | tr -d '${}/' | sort -u); do
    active $TOOLS | grep -qE "^$v=[^[:space:]\"']+" || missing="$missing $v"
  done
  assert_equals "" "$missing" "Every \${X_VERSION} used must be defined with a non-empty value at the top of install-tools.sh"
}

function test_image_and_ci_install_only_through_install_tools() {
  assert_equals "" "$(active $DF | grep -E '^RUN' | grep -vE '^RUN (/tmp/install-tools\.sh --slices /slices|/tmp/slices/[a-z-]+\.sh)$')" "Dockerfile RUN lines must only cut slices of install-tools.sh or run one slice (/tmp/slices/<tool>.sh)"
  assert_equals "" "$(active $CI | grep -E "(apt-get|apt|npm|pip|pip3|go|cargo|brew|gem) +install")" "CI setup steps must install tools via scripts/install-tools.sh, not package managers inline"
  assert_not_equals "" "$(active $CI | grep 'install-tools.sh')" "copilot-setup-steps.yml must call scripts/install-tools.sh"
}

function test_dockerfile_has_one_tool_per_layer() {
  local prev="" line t bad=""
  while IFS= read -r line; do
    if [[ "$line" =~ ^RUN\ /tmp/slices/([a-z-]+)\.sh$ ]]; then
      t=${BASH_REMATCH[1]}
      [[ "$prev" == "COPY --from=slices /slices/$t.sh /tmp/slices/$t.sh" ]] || bad="$bad $t"
    fi
    prev=$line
  done < <(active $DF)
  assert_equals "" "$bad" "Each tool layer is 'COPY --from=slices /slices/<tool>.sh ...' immediately followed by 'RUN /tmp/slices/<tool>.sh'"
  assert_equals "" "$(active $DF | grep -E '^RUN' | grep -E '&&')" "No chained commands in a RUN layer"
  assert_not_equals "" "$(active $DF | grep -E '^RUN /tmp/slices/')" "Dockerfile must install tools with per-tool slices"
}

function test_a_tools_layer_depends_only_on_that_tools_slice() {
  local final copy
  final=$(active $DF | grep -nE '^FROM ' | tail -1 | cut -d: -f1); copy=$(active $DF | grep -nE '^COPY scripts/install-tools\.sh ' | head -1 | cut -d: -f1)
  assert_equals 1 "$(active $DF | grep -cE '^(COPY|ADD) .*install-tools\.sh')" "The whole installer may be copied exactly once (it changes whenever any pin changes)"
  assert_not_equals "" "$copy" "The installer copy is needed to cut slices"
  assert_equals 1 "$([ "${copy:-999}" -lt "${final:-0}" ] && echo 1 || echo 0)" "The installer copy must be in the slicing stage, before the final FROM"
  assert_equals "" "$(active $DF | tail -n +$((${final:-0} + 1)) | grep -E '^(COPY|ADD) ' | grep -vE '^COPY --from=slices /slices/[a-z-]+\.sh /tmp/slices/')" "The final stage may copy only slices, so a pin change rebuilds only that tool's layer"
  assert_not_equals "" "$(active $DF | grep -E '^RUN /tmp/install-tools\.sh --slices ')" "A slicing stage must run install-tools.sh --slices"
}

function test_docker_build_context_is_minimal() {
  local missing="" e
  for e in .git .worktrees secrets '.env'; do
    grep -qxE "$e/?\*{0,2}" .dockerignore 2>/dev/null || missing="$missing $e"
  done
  assert_equals "" "$missing" ".dockerignore must exclude these so a new worktree does not bust the image cache"
  assert_equals "" "$(active $DF | grep -E '^(COPY|ADD) ' | grep -vE '^COPY (scripts/install-tools\.sh|--from=slices) ')" "Dockerfile may COPY only scripts/install-tools.sh and slices"
}

function test_no_secrets_in_the_dev_environment_files() {
  local f
  for f in $DC $DF $DEV $TOOLS; do
    assert_equals "" "$(active $f | grep -nE "AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{30,}|(SECRET|TOKEN|PASSWORD|API_KEY|ACCESS_KEY)[A-Z_]*=[\"']?[A-Za-z0-9/+=]{16,}")" "$f holds something that looks like a secret; secrets go in gitignored secrets/ or .env"
  done
}

function test_secrets_and_env_files_are_gitignored() {
  local missing="" e
  for e in 'secrets/' '.env'; do grep -qxF "$e" .gitignore 2>/dev/null || missing="$missing $e"; done
  assert_equals "" "$missing" ".gitignore must list these"
}

function test_devcontainer_forwards_no_empty_env() {
  assert_equals "" "$(active $DC | grep -E '\$\{localEnv:[A-Za-z0-9_]+\}')" "Forwarding \${localEnv:X} with no default passes an empty value (an empty AWS_PROFILE breaks aws and terraform); give a default or drop it"
}

function test_devcontainer_has_no_host_only_mounts() {
  assert_equals "" "$(active $DC | grep -E 'source=[^,"]*\$\{localEnv:(HOME|USERPROFILE)\}')" "Do not bind-mount from the host home: it does not exist on every host"
}

function test_dev_sh_runs_any_command_and_docs_use_it() {
  assert_not_equals "" "$(first_line 'exec .*"\$@"|exec .*"\$\{@' $DEV)" "dev.sh must exec the command it is given"
  assert_equals "" "$(grep -rnE 'docker (exec|run)|devcontainer (exec|up)' README.md docs --include='*.md' 2>/dev/null | cut -c1-120)" "Docs must say 'scripts/dev.sh <cmd>', not call the container CLI directly"
}

function test_dev_sh_makes_git_work_in_worktrees() {
  assert_not_equals "" "$(first_line 'GIT_DIR=' $DEV)" "dev.sh must set GIT_DIR for commands run in a worktree (its .git file points at a host path)"
  assert_not_equals "" "$(first_line 'GIT_WORK_TREE=' $DEV)" "dev.sh must set GIT_WORK_TREE for commands run in a worktree"
  assert_not_equals "" "$(first_line 'git-common-dir|worktrees' $DEV)" "dev.sh must resolve the main repo root (git-common-dir), not assume the cwd is it"
}

function test_dev_sh_warm_path_skips_cold_only_work() {
  local gate; gate=$(first_line '^if ! container_running' $DEV)
  assert_not_equals "" "$gate" "dev.sh needs an 'if ! container_running' gate so a running container skips start-up work"
  local p l bad=""
  for p in 'api/v1/validate' 'gh auth token' 'git config --global' 'devcontainer up'; do
    l=$(first_line "$p" $DEV)
    [[ -z "$l" || "${gate:-999999}" -lt "$l" ]] || bad="$bad '$p'(line $l)"
  done
  assert_equals "" "$bad" "These must come after the container_running gate (warm runs do only the exec)"
}

function test_dev_sh_loads_aws_secrets_without_printing_them() {
  assert_not_equals "" "$(first_line 'secrets/aws\.secrets' $DEV)" "dev.sh must load secrets/aws.secrets for the command it runs"
  assert_not_equals "" "$(first_line 'unset AWS_PROFILE' $DEV)" "dev.sh must drop an empty AWS_PROFILE"
  assert_equals "" "$(active $DEV | grep -E 'secrets/' | grep -E '(^|[^a-z])(cat|echo|printf|tee|head|tail)( |$)|set -x|xtrace')" "dev.sh must never print or trace the contents of secrets/"
}

function test_dev_sh_network_calls_are_bounded_and_probe_first() {
  local f
  for f in $DEV scripts/require-network.sh; do
    assert_equals "" "$(active $f | grep -E '(^|[ (])curl ' | grep -v -e '--max-time')" "Every curl in $f needs --max-time so offline never hangs"
  done
  assert_not_equals "" "$(first_line '(^|[ (])curl ' scripts/require-network.sh)" "scripts/require-network.sh is the one shared connectivity probe"
  local probe curl; probe=$(first_line 'require-network' $DEV); curl=$(first_line '(^|[ (])curl ' $DEV)
  assert_equals 1 "$([ -z "$curl" ] || { [ -n "$probe" ] && [ "$probe" -lt "$curl" ]; } && echo 1 || echo 0)" "dev.sh must call scripts/require-network.sh before any curl"
}

function test_live_checks_probe_the_network_before_any_call() {
  local n body bad="" guard call net='(^|[;&|(])[[:space:]]*(curl|getent|wget|git (fetch|ls-remote|clone|pull)|npm (view|install))[[:space:]]'
  for n in $(grep -oE '^function test_[A-Za-z0-9_]+' $SELF | sed 's/function //'); do
    case $n in *probe_the_network*|*network_calls*) continue ;; esac
    body=$(sed -n "/^function $n(/,/^}/p" $SELF | grep -vE '^[[:space:]]*#')
    call=$(echo "$body" | grep -nE "$net" | head -1 | cut -d: -f1)
    guard=$(echo "$body" | grep -n 'offline && return' | head -1 | cut -d: -f1)
    [ -z "$call" ] || { [ -n "$guard" ] && [ "$guard" -lt "$call" ]; } || bad="$bad $n"
  done
  assert_equals "" "$bad" "A test that touches the network must run 'offline && return' before its first network command (one shared probe, fails at once with 'offline: <target>')"
}

function test_dev_sh_help_exits_before_any_work() {
  local help work
  help=$(first_line 'in -h\|--help\)' $DEV)
  work=$(first_line 'docker|devcontainer|curl|git |gh |require-network|\. ' $DEV)
  assert_not_equals "" "$help" "dev.sh must handle -h/--help"
  assert_equals 1 "$([ -n "$help" ] && [ "$help" -lt "${work:-999999}" ] && echo 1 || echo 0)" "--help must be handled before any docker, devcontainer, git, curl or .env work"
  assert_not_equals "" "$(grep -E '^# Usage:' $DEV)" "dev.sh header must have a 'Usage:' line (it is the --help text)"
  assert_equals "" "$(for f in --refresh --recreate; do grep -q -e "$f" <(grep -E '^# ' $DEV) || echo $f; done)" "--help text must mention every flag"
}

# Live checks (tool-delegated): they need the container and the network, so they never run under CHECK_ROOT.
function test_tool_versions_match_pins() {
  local v name out bad=""
  declare -A cmd=([AWS_CLI]="aws --version" [NODE]="node --version" [TERRAFORM]="terraform version" [GITLEAKS]="gitleaks version" [BASHUNIT]="bashunit --version" [YQ]="yq --version" [RENOVATE]="renovate --version")
  for name in "${!cmd[@]}"; do
    v=$(grep -E "^${name}_VERSION=" $TOOLS | cut -d= -f2)
    [[ -z "$v" ]] && continue
    out=$(${cmd[$name]} 2>&1)
    [[ "$out" == *"$v"* ]] || bad="$bad $name(pinned $v, found: $(echo "$out" | head -1))"
  done
  assert_equals "" "$bad" "Installed tools must match the pins in install-tools.sh"
}

function test_dns_and_registries_are_reachable() {
  offline && return
  local h bad=""
  for h in github.com registry.npmjs.org releases.hashicorp.com; do
    curl -fsSI --max-time 5 "https://$h" >/dev/null 2>&1 || bad="$bad $h"
  done
  assert_equals "" "$bad" "DNS and HTTPS must work for the tool registries"
}

function test_gitleaks_finds_no_secrets() {
  local bad="" d
  for d in .devcontainer scripts; do gitleaks detect --no-git --source "$d" >/dev/null 2>&1 || bad="$bad $d"; done
  assert_equals "" "$bad" "gitleaks must find no secrets in the dev environment files (secrets/ is gitignored and not scanned)"
}
