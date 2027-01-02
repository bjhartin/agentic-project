FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

COPY scripts/install-tools.sh /tmp/install-tools.sh
RUN /tmp/install-tools.sh jdk
RUN /tmp/install-tools.sh node
RUN /tmp/install-tools.sh jq
RUN /tmp/install-tools.sh yq
