#!/usr/bin/env bash
# Single source of tool versions for the devcontainer image and the Copilot cloud agent.
# Usage: install-tools.sh [tool ...]   (no arguments installs everything)
# Tools: apt jdk node aws gh gitleaks npm-tools coursier terraform bashunit jq yq
set -euo pipefail

NODE_VERSION=24.24.0
RENOVATE_VERSION=45.60.3
GITLEAKS_VERSION=8.21.2
TERRAFORM_VERSION=1.10.5
BASHUNIT_VERSION=0.53.0
YQ_VERSION=4.44.3
AWSCLI_VERSION=2.43.3
COURSIER_VERSION=2.1.24

SUDO=""
[ "$(id -u)" -eq 0 ] || SUDO="sudo"
BIN=/usr/local/bin
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

apt_install() {
  $SUDO apt-get update
  $SUDO apt-get install -y --no-install-recommends "$@"
  $SUDO rm -rf /var/lib/apt/lists/*
}

install_jdk() { apt_install openjdk-21-jdk-headless unzip; }

install_node() {
  curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.gz" \
    | $SUDO tar -xz -C /usr/local --strip-components=1 --exclude='*.md' --exclude=LICENSE
}

install_aws() {
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m)-${AWSCLI_VERSION}.zip" -o "$TMP/aws.zip"
  unzip -q "$TMP/aws.zip" -d "$TMP"
  $SUDO "$TMP/aws/install" --update
}

install_gh() {
  command -v gh >/dev/null && return 0
  $SUDO curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /usr/share/keyrings/githubcli.gpg
  echo "deb [signed-by=/usr/share/keyrings/githubcli.gpg] https://cli.github.com/packages stable main" \
    | $SUDO tee /etc/apt/sources.list.d/github-cli.list >/dev/null
  apt_install gh
}

install_gitleaks() {
  curl -fsSL "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz" \
    | $SUDO tar -xz -C "$BIN" gitleaks
}

install_npm_tools() { $SUDO npm install -g @github/copilot @redocly/cli "renovate@${RENOVATE_VERSION}"; }

# Installs to $HOME/.local/share/coursier/bin; callers put that on PATH.
install_coursier() {
  curl -fsSL "https://github.com/coursier/coursier/releases/download/v${COURSIER_VERSION}/cs-x86_64-pc-linux.gz" \
    | gzip -d > "$TMP/cs"
  chmod +x "$TMP/cs"
  "$TMP/cs" setup --yes --apps sbt,scalafmt,metals
}

install_terraform() {
  curl -fsSL "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip" -o "$TMP/tf.zip"
  $SUDO unzip -qo "$TMP/tf.zip" -d "$BIN" terraform
}

install_bashunit() {
  $SUDO curl -fsSL "https://github.com/TypedDevs/bashunit/releases/download/${BASHUNIT_VERSION}/bashunit" -o "$BIN/bashunit"
  $SUDO chmod +x "$BIN/bashunit"
}

install_jq() { apt_install jq; }

install_yq() {
  $SUDO curl -fsSL "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_amd64" -o "$BIN/yq"
  $SUDO chmod +x "$BIN/yq"
}

ALL=(jdk node aws gh gitleaks npm-tools coursier terraform bashunit jq yq)

# --slices <dir>: write one standalone script per tool (its pins, helpers and install function). The Dockerfile copies
# each slice into its own layer, so a layer rebuilds only when that tool's pins or code change, never for another tool's.
if [ "${1:-}" = --slices ]; then
  dir=${2:?usage: install-tools.sh --slices <dir>}
  mkdir -p "$dir"
  for tool in "${ALL[@]}"; do
    fn="install_${tool//-/_}"
    {
      echo '#!/usr/bin/env bash'
      echo 'set -euo pipefail'
      for v in $(declare -f "$fn" | grep -oE '[A-Z0-9_]+_VERSION' | sort -u); do declare -p "$v"; done
      echo 'SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"'
      echo 'BIN=/usr/local/bin; TMP="$(mktemp -d)"; trap '"'"'rm -rf "$TMP"'"'"' EXIT'
      declare -f "$fn"
      ! declare -f "$fn" | grep -q apt_install || declare -f apt_install
      echo "$fn"
    } > "$dir/$tool.sh"
    chmod +x "$dir/$tool.sh"
  done
  exit 0
fi

[ "$#" -gt 0 ] || set -- "${ALL[@]}"

for tool in "$@"; do
  echo "==> $tool"
  case "$tool" in
    jdk|node|aws|gh|gitleaks|coursier|terraform|bashunit|jq|yq) "install_$tool" ;;
    npm-tools) install_npm_tools ;;
    *) echo "unknown tool: $tool" >&2; exit 2 ;;
  esac
done
