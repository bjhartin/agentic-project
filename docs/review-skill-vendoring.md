# Review skills: how to get them into Copilot code review

Handoff for an agent. Findings are from experiments on 2026-12-07 and 2026-12-08;
the run IDs are public workflow runs in `bjhartin/agentic-project`.

## Status

- Done: `streaming-data-pr-review` is vendored in this repo with APM, pinned to
  producer commit `c91a262` (`apm.yml`, `apm.lock.yaml`, `.agents/skills/`). Draft #69
  showed a managed review applying an APM-deployed copy of it and citing its rule
  (`SCALA-RULE:NO-PARTIAL-ACCESSORS`) on a seeded defect. One defect, one run.
- Not done: the audit that fails a PR when the vendored copy differs from the lockfile,
  release tags, Renovate. The "Work to do" section below still applies to those.

## Goal

Maintain building-block skills once, in the marketplace plugins under
`.github/plugins/`, and have Copilot **code review** (not just the CLI or the cloud
coding agent) apply them in every consuming repo. Updates must be versioned (semver)
and bot-friendly (Renovate or Dependabot), and drift must fail CI.

## Conclusion

Review sees only skills that are **committed in the PR's head commit**. So review
skills must be vendored (copied and committed) into each consuming repo. APM
(`microsoft/apm`) does the copying, pinning and drift checking. Everything else we
tried was ignored.

## What review loads, by experiment

| Route | Result | Evidence |
|---|---|---|
| Plugin enabled in `.github/copilot/settings.json` | Ignored. `catalogEntries=0` | run 47860591052 (PR #47) |
| Skill committed at `.agents/skills/<name>/SKILL.md` on the PR branch | **Works.** In the catalog; all three reviewers and the aggregator invoked it; the comment followed the rule | run 47877521105 (PR #48) |
| Setup step copies a skill into `.agents/skills/` (uncommitted) | Not tested validly in #48. See "Pitfalls" | |
| Setup step copies and makes a runner-local commit | Ignored. The review resets the checkout to the PR head SHA ("checked out but at commit X instead of Y"), then `catalogEntries=0` | run 48114508262 (PR #49) |
| Skills in `~/.copilot/skills`, `~/.agents/skills`, or `COPILOT_SKILLS_DIRS` (env var written to `GITHUB_ENV`) | Ignored. The env var reached the review step, but `catalogEntries=0` | run 48118815751 (PR #54) |

GitHub's tutorial (`docs.github.com/en/copilot/tutorials/customize-code-review`)
agrees: instructions and skills are read from the PR head branch; supported files are
`copilot-instructions.md`, `*.instructions.md` (with `applyTo`) and `AGENTS.md`;
instructions that point at external links are **not** followed. Org-level custom
instructions also apply to review, but cover instructions only, not skills.

The catalog does not require a particular name. `.agents/skills/` worked. The CLI
docs list `.github/skills/` and `.claude/skills/` as project locations too, but only
`.agents/skills/` was tested against review.

## How a review run works (for finding other hooks)

Trigger: requesting a review makes the `sweagentd` service dispatch a GitHub-owned
workflow (event `dynamic`, workflow "Copilot", job `copilot-pull-request-reviewer`).

Job steps, in order:

1. Validate the firewall; pre-cache the Playwright MCP server.
2. Download the runtime.
3. **User-configured setup steps.** Our `copilot-code-review.yml` steps are spliced
   into this job. The job must be named `copilot-setup-steps`, or the file is ignored
   and `copilot-setup-steps.yml` is used. Our `actions/checkout@v4` runs here.
4. Download `autofind.js`, generate a firewall CA, start the MCP servers
   (`playwright`, `github-mcp-server`, read-only).
5. `autofind.js cca-setup`.
6. "Processing Request": starts git-proxy, then runs the review under the firewall:
   fork gate, diff fetch, **verify or reset the checkout to the PR head SHA**, build
   custom instructions, build the skill catalog, three parallel ensemble reviewers
   (Copilot SDK sessions), a severity classifier, an aggregator that filters and
   dedups, then "Reporting results to sweagentd", which posts the review.
7. Clean-up.

The aggregator drops comments that are not objective defects. A rule that flags an
arbitrary name (our first probe) was dropped even though the reviewer read the skill.
Test skills with real defects.

## Pitfalls (each cost us a run)

- **Review uses `copilot-code-review.yml` from the default branch**, not the PR
  branch. Setup-step edits made on a PR branch never run. Our "setup copy is ignored"
  result in PR #48 was invalid for this reason (the step never ran). The workflow
  must be on `main` to be tested.
- **Check the step list.** `gh run view <id> --json jobs -q '.jobs[].steps[]|.name'`
  shows whether your step actually ran. Review runs are found with
  `gh run list --event dynamic`.
- Review reads the head branch, so a PR can edit the rules it is reviewed under.
  GitHub's own awesome-copilot repo treats review-policy files as security-sensitive.
  Review changes to `.agents/skills/` carefully.
- `git revert --no-edit HEAD -q` failed silently once and an amend re-committed the
  change. Verify reverts with `git diff <good-commit> HEAD`.

## APM trial (microsoft/apm 0.40.0, scratch dir, nothing committed)

Install: `pip install apm-cli` (Python). Also `winget`/`scoop`.

`apm.yml` used:

```yaml
name: apm-trial
version: 0.1.0
targets: [copilot]
dependencies:
  apm:
    - git: bjhartin/agentic-project
      path: .github/plugins/review/skills/code-review
      ref: main
```

Tested:

- `apm install` (with `GITHUB_TOKEN` set) fetched the skill and deployed it to
  `.agents/skills/code-review/SKILL.md`, the directory review scans. It wrote
  `apm.lock.yaml` (`lockfile_version: '4'`) with the resolved commit, and a SHA-256
  hash per deployed file. `apm_modules/` is added to `.gitignore`; `apm.yml`,
  `apm.lock.yaml` and the deployed files are what you commit.
- `apm audit --ci` passed on a clean tree (15 checks, "no drift detected against
  lockfile"). After appending a line to the deployed `SKILL.md` it exited 1:
  "Drift detected: 1 file(s) modified".
- `apm outdated` reported "All dependencies are up-to-date".

From APM's docs, **not tested**:

- Pins: `#v1.2.0` exact tag; `#^1.1.0` and `#~1.1.0` ranges resolved by `apm update`;
  `#<sha>`; package-scoped tags such as `review-v1.4.0`. `apm install --frozen`
  installs exactly the lockfile.
- Renovate has an `apm` manager that updates exact `#ref` pins. Dependabot has an
  `apm` ecosystem, but its bundled APM predates lockfile v4 and its PRs can fail
  until dependabot-core#16792 ships. Prefer Renovate for now.
- `microsoft/apm-action` installs from the lockfile in CI.
- Our repo has **no tags yet**, so a tag-pinned consumer is untested.

## Proposed convention

1. Skills are authored in the marketplace plugins (`.github/plugins/<plugin>/skills/`)
   and released with semver tags per plugin: `<plugin>-vX.Y.Z` (for example
   `review-v0.2.0`). The existing plugin version bump and CHANGELOG discipline in
   `building-block-skill` stay the source of the version.
2. A consuming repo has `apm.yml` pinned to an **exact tag**, plus the committed
   `apm.lock.yaml` and the committed deployed `.agents/skills/`.
3. CI runs `apm audit --ci` on every PR, so a hand edit or stale copy fails.
4. Renovate bumps tags and regenerates the lockfile; a human reviews the lockfile
   diff next to the plugin CHANGELOG.

## Work to do

1. **Ask the user first**: APM is Python, and repo scripts are Bash/jq/yq only. The
   user asked to try APM and is leaning toward vendoring, but has not approved adding
   Python to the devcontainer or CI. Prefer `microsoft/apm-action` in CI.
2. Tag the first plugin release in this repo and verify `apm install` with a
   `#<plugin>-vX.Y.Z` pin and a path into a monorepo plugin. Check that
   package-scoped tags resolve for a `path:` dependency.
3. Make this repo the first consumer: `apm.yml`, `apm.lock.yaml`, deployed
   `.agents/skills/`, and an `apm audit --ci` workflow. Confirm review then
   applies a real-defect skill (use a throwaway PR, as in the experiments).
4. Add a Renovate config and verify it opens a bump PR for a new tag.
5. Decide whether `copilot-code-review.yml` should stay a bare checkout. It should:
   nothing in setup can add skills.
6. Possibly file an APM issue if path-pinned monorepo tags don't work.

## Open questions

- Whether review also scans `.github/skills/` (untested; `.agents/skills/` works).
- Whether the head-checkout reset also discards uncommitted files (inferred, not
  logged).
- Community discussion for a plugin-aware review: orgs/community/discussions/215058.
