# Scores: building-block-dev-environment

| Date | Skill version | Pass rate | Notes |
|---|---|---|---|
| 2027-01-02 | 0.1.0 | baseline on today's tree: 5/15 checks green, 10 red; evals 1-6, 8 not yet run by an agent | Rule checks red (9): pins (coursier `latest`, awscli unversioned), one tool per layer (`jq yq`), build context (no `.dockerignore`), forwarded empty `AWS_PROFILE`, host `~/.aws` mount, README calls `devcontainer exec`/`up`, no worktree `GIT_DIR`/`GIT_WORK_TREE`, no warm-path gate in `dev.sh`, no `secrets/aws.secrets` loading. Green: install only via install-tools.sh, no secrets, gitignore, tool versions match pins, gitleaks. Live DNS check red (1): the host's internet was down during the run (host curl also timed out), so that one is environmental, not a tree defect. Fixtures: 12 rule checks pass on good and fail on bad; 3 tool-delegated. Known gap: the single early `COPY install-tools.sh` busts every layer when any pin changes (eval 3). |
