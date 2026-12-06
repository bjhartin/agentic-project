#!/usr/bin/env bash
set -euo pipefail

# Coursier bootstraps sbt, scalafmt, and the Scala toolchain.
curl -fL "https://github.com/coursier/coursier/releases/latest/download/cs-x86_64-pc-linux.gz" | gzip -d > /tmp/cs
chmod +x /tmp/cs
/tmp/cs setup --yes --apps sbt,scalafmt,metals
rm /tmp/cs
grep -q 'coursier/bin' ~/.bashrc || echo 'export PATH="$PATH:$HOME/.local/share/coursier/bin"' >> ~/.bashrc

# Copilot CLI + secret scanning
npm install -g @github/copilot
curl -sSfL https://github.com/gitleaks/gitleaks/releases/download/v8.21.2/gitleaks_8.21.2_linux_x64.tar.gz | sudo tar -xz -C /usr/local/bin gitleaks
git config core.hooksPath .githooks

copilot plugin marketplace add "$(git config --get remote.origin.url 2>/dev/null || echo .)" || true
