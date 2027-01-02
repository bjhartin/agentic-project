FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04 AS slices
COPY scripts/install-tools.sh /tmp/install-tools.sh
RUN /tmp/install-tools.sh --slices /slices

FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04
COPY scripts/install-tools.sh /tmp/install-tools.sh
COPY --from=slices /slices/jdk.sh /tmp/slices/jdk.sh
RUN /tmp/slices/jdk.sh
COPY --from=slices /slices/node.sh /tmp/slices/node.sh
RUN /tmp/slices/node.sh
COPY --from=slices /slices/jq.sh /tmp/slices/jq.sh
RUN /tmp/slices/jq.sh
COPY --from=slices /slices/yq.sh /tmp/slices/yq.sh
RUN /tmp/slices/yq.sh
