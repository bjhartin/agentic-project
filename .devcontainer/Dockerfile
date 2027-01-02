FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04@sha256:d94c97dd9cacf183d0a6fd12a8e87b526e9e928307674ae9c94139139c0c6eae AS slices

# Versions live in scripts/install-tools.sh (shared with the Copilot cloud agent's setup steps). This stage cuts it into
# one script per tool; the final stage copies each slice into its own layer. COPY --from is cached by file content, so
# bumping one tool's pin rebuilds only that tool's layer (and the ones after it), never the whole image.
COPY scripts/install-tools.sh /tmp/install-tools.sh
RUN /tmp/install-tools.sh --slices /slices

FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04@sha256:d94c97dd9cacf183d0a6fd12a8e87b526e9e928307674ae9c94139139c0c6eae

COPY --from=slices /slices/jdk.sh /tmp/slices/jdk.sh
RUN /tmp/slices/jdk.sh
COPY --from=slices /slices/node.sh /tmp/slices/node.sh
RUN /tmp/slices/node.sh
COPY --from=slices /slices/aws.sh /tmp/slices/aws.sh
RUN /tmp/slices/aws.sh
COPY --from=slices /slices/gh.sh /tmp/slices/gh.sh
RUN /tmp/slices/gh.sh
COPY --from=slices /slices/gitleaks.sh /tmp/slices/gitleaks.sh
RUN /tmp/slices/gitleaks.sh
COPY --from=slices /slices/npm-tools.sh /tmp/slices/npm-tools.sh
RUN /tmp/slices/npm-tools.sh

# Host docker is rootless: host uid maps to container root, so run as root to own the workspace.
COPY --from=slices /slices/coursier.sh /tmp/slices/coursier.sh
RUN /tmp/slices/coursier.sh
ENV PATH="${PATH}:/root/.local/share/coursier/bin"

COPY --from=slices /slices/terraform.sh /tmp/slices/terraform.sh
RUN /tmp/slices/terraform.sh
COPY --from=slices /slices/bashunit.sh /tmp/slices/bashunit.sh
RUN /tmp/slices/bashunit.sh
COPY --from=slices /slices/jq.sh /tmp/slices/jq.sh
RUN /tmp/slices/jq.sh
COPY --from=slices /slices/yq.sh /tmp/slices/yq.sh
RUN /tmp/slices/yq.sh
