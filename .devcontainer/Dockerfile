FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04@sha256:d94c97dd9cacf183d0a6fd12a8e87b526e9e928307674ae9c94139139c0c6eae

# Versions live in scripts/install-tools.sh (shared with the Copilot cloud agent's setup steps).
# One tool per layer so a failing step rebuilds alone and successes stay cached.
COPY scripts/install-tools.sh /tmp/install-tools.sh
RUN /tmp/install-tools.sh jdk
RUN /tmp/install-tools.sh node
RUN /tmp/install-tools.sh aws
RUN /tmp/install-tools.sh gh
RUN /tmp/install-tools.sh gitleaks
RUN /tmp/install-tools.sh npm-tools

# Host docker is rootless: host uid maps to container root, so run as root to own the workspace.
RUN /tmp/install-tools.sh coursier
ENV PATH="${PATH}:/root/.local/share/coursier/bin"

RUN /tmp/install-tools.sh terraform
RUN /tmp/install-tools.sh bashunit
RUN /tmp/install-tools.sh jq yq
