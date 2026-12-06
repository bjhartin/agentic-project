FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

# One concern per layer so a failing step rebuilds alone and successes stay cached.
RUN apt-get update && apt-get install -y --no-install-recommends \
      openjdk-21-jdk-headless unzip \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://nodejs.org/dist/v22.23.5/node-v22.23.5-linux-x64.tar.gz \
    | tar -xz -C /usr/local --strip-components=1 --exclude='*.md' --exclude=LICENSE

RUN curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip -o /tmp/aws.zip \
    && unzip -q /tmp/aws.zip -d /tmp && /tmp/aws/install && rm -rf /tmp/aws /tmp/aws.zip

RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      -o /usr/share/keyrings/githubcli.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/githubcli.gpg] https://cli.github.com/packages stable main" \
      > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update && apt-get install -y gh && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://github.com/gitleaks/gitleaks/releases/download/v8.21.2/gitleaks_8.21.2_linux_x64.tar.gz \
    | tar -xz -C /usr/local/bin gitleaks

RUN npm install -g @github/copilot @redocly/cli

# Host docker is rootless: host uid maps to container root, so run as root to own the workspace.
RUN curl -fsSL "https://github.com/coursier/coursier/releases/latest/download/cs-x86_64-pc-linux.gz" \
      | gzip -d > /tmp/cs && chmod +x /tmp/cs \
    && /tmp/cs setup --yes --apps sbt,scalafmt,metals && rm /tmp/cs
ENV PATH="${PATH}:/root/.local/share/coursier/bin"

RUN curl -fsSL https://releases.hashicorp.com/terraform/1.10.5/terraform_1.10.5_linux_amd64.zip -o /tmp/tf.zip \
    && unzip -q /tmp/tf.zip -d /usr/local/bin terraform && rm /tmp/tf.zip

RUN curl -fsSL https://github.com/TypedDevs/bashunit/releases/download/0.53.0/bashunit -o /usr/local/bin/bashunit \
    && chmod +x /usr/local/bin/bashunit

RUN apt-get update && apt-get install -y --no-install-recommends jq && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL https://github.com/mikefarah/yq/releases/download/v4.44.3/yq_linux_amd64 -o /usr/local/bin/yq \
    && chmod +x /usr/local/bin/yq
