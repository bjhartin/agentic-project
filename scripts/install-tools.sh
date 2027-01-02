#!/usr/bin/env bash
# Single source of tool versions for the devcontainer image and the Copilot cloud agent.
# Usage: install-tools.sh [tool ...]   (no arguments installs everything)
# Tools: apt jdk node aws gh gitleaks npm-tools coursier terraform bashunit jq yq
set -euo pipefail

# Every pin is an exact version preceded by a `# renovate:` annotation; renovate.json has one
# regex manager for them (see scripts/check-renovate.sh). Only unzip (OS plumbing) is unpinned.
# renovate: datasource=node-version depName=node versioning=node extractVersion=^v?(?<version>.+)$
NODE_VERSION=24.24.0
# renovate: datasource=github-releases depName=adoptium/temurin21-binaries versioning=loose extractVersion=^jdk-(?<version>.+)$
JDK_VERSION=21.0.13.1+2
# renovate: datasource=github-tags depName=aws/aws-cli
AWS_CLI_VERSION=2.43.3
# renovate: datasource=github-releases depName=cli/cli extractVersion=^v(?<version>.+)$
GH_VERSION=2.106.1
# renovate: datasource=github-releases depName=gitleaks/gitleaks extractVersion=^v(?<version>.+)$
GITLEAKS_VERSION=8.21.2
# renovate: datasource=github-releases depName=hashicorp/terraform extractVersion=^v(?<version>.+)$
TERRAFORM_VERSION=1.10.5
# renovate: datasource=github-releases depName=TypedDevs/bashunit
BASHUNIT_VERSION=0.53.0
# renovate: datasource=github-releases depName=jqlang/jq extractVersion=^jq-(?<version>.+)$
JQ_VERSION=1.7.1
# renovate: datasource=github-releases depName=mikefarah/yq extractVersion=^v(?<version>.+)$
YQ_VERSION=4.44.3
# renovate: datasource=github-releases depName=coursier/coursier extractVersion=^v(?<version>.+)$
COURSIER_VERSION=2.1.27
# renovate: datasource=github-releases depName=sbt/sbt extractVersion=^v(?<version>.+)$
SBT_LAUNCHER_VERSION=2.1.2
# renovate: datasource=github-releases depName=scalameta/scalafmt extractVersion=^v(?<version>.+)$
SCALAFMT_CLI_VERSION=3.11.5
# renovate: datasource=github-releases depName=scalameta/metals extractVersion=^v(?<version>.+)$
METALS_VERSION=1.6.9
# renovate: datasource=npm depName=@github/copilot
COPILOT_CLI_VERSION=1.0.129
# renovate: datasource=npm depName=@redocly/cli
REDOCLY_CLI_VERSION=2.99.0
# renovate: datasource=npm depName=renovate
RENOVATE_VERSION=45.60.3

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

install_jdk() {
  apt_install unzip
  local file="OpenJDK21U-jdk_x64_linux_hotspot_${JDK_VERSION//+/_}.tar.gz"
  $SUDO mkdir -p /usr/lib/jvm/temurin-21
  curl -fsSL "https://github.com/adoptium/temurin21-binaries/releases/download/jdk-${JDK_VERSION//+/%2B}/${file}" \
    | $SUDO tar -xz -C /usr/lib/jvm/temurin-21 --strip-components=1
  for bin in java javac jar; do $SUDO ln -sf "/usr/lib/jvm/temurin-21/bin/$bin" "$BIN/$bin"; done
}

install_node() {
  curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.gz" \
    | $SUDO tar -xz -C /usr/local --strip-components=1 --exclude='*.md' --exclude=LICENSE
}

install_aws() {
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m)-${AWS_CLI_VERSION}.zip" -o "$TMP/aws.zip"
  unzip -q "$TMP/aws.zip" -d "$TMP"
  $SUDO "$TMP/aws/install" --update
}

install_gh() {
  curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_amd64.tar.gz" \
    | $SUDO tar -xz -C /usr/local --strip-components=1 "gh_${GH_VERSION}_linux_amd64/bin/gh"
}

install_gitleaks() {
  curl -fsSL "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz" \
    | $SUDO tar -xz -C "$BIN" gitleaks
}

install_npm_tools() {
  $SUDO npm install -g "@github/copilot@${COPILOT_CLI_VERSION}" "@redocly/cli@${REDOCLY_CLI_VERSION}" "renovate@${RENOVATE_VERSION}"
}

# Installs to $HOME/.local/share/coursier/bin; callers put that on PATH.
install_coursier() {
  curl -fsSL "https://github.com/coursier/coursier/releases/download/v${COURSIER_VERSION}/cs-x86_64-pc-linux.gz" \
    | gzip -d > "$TMP/cs"
  chmod +x "$TMP/cs"
  "$TMP/cs" setup --yes --apps "sbt:${SBT_LAUNCHER_VERSION},scalafmt:${SCALAFMT_CLI_VERSION},metals:${METALS_VERSION}"
}

install_terraform() {
  curl -fsSL "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip" -o "$TMP/tf.zip"
  $SUDO unzip -qo "$TMP/tf.zip" -d "$BIN" terraform
}

install_bashunit() {
  $SUDO curl -fsSL "https://github.com/TypedDevs/bashunit/releases/download/${BASHUNIT_VERSION}/bashunit" -o "$BIN/bashunit"
  $SUDO chmod +x "$BIN/bashunit"
}

install_jq() {
  $SUDO curl -fsSL "https://github.com/jqlang/jq/releases/download/jq-${JQ_VERSION}/jq-linux-amd64" -o "$BIN/jq"
  $SUDO chmod +x "$BIN/jq"
}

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
