#!/usr/bin/env bash
set -euo pipefail
NODE_VERSION=24.24.0
COURSIER_VERSION=2.1.24
AWSCLI_VERSION=2.17.0

install_node() {
  curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.gz" | tar -xz
}
install_aws() {
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64-${AWSCLI_VERSION}.zip" -o aws.zip
}
install_coursier() {
  curl -fsSL "https://github.com/coursier/coursier/releases/download/v${COURSIER_VERSION}/cs-x86_64-pc-linux.gz" | gzip -d
}
