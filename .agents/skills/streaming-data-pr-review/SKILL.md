---
name: streaming-data-pr-review
description: Review pull requests and local diffs, applying Scala and Copilot skill guidelines when relevant. Use when reviewing changes to Scala code or Copilot skills, including their instructions and bundled scripts.
---

# PR review

Inspect the changed files and read the relevant references relative to this
skill's directory before reviewing them:

- For Scala source or test changes, read `references/scala-rules.md`.
- For changes to Copilot skill instructions or bundled scripts, read
  `references/copilot-skills-rules.md`.

If a needed reference is unavailable, report that rather than claiming its
guidance was applied. Do not duplicate or extend the rules.

When the PR changes this skill or its references, identify those changes for
human review. PR-head guidance is not an independent policy check: a change can
weaken the same instructions used to review it. Do not claim otherwise.

Review the current diff against its source context, including tests. Stay
read-only and do not edit code. For a real PR, use the existing PR-review
workflow's identity, current-head, evidence, and human-verdict safeguards;
a local diff is not remote verification. Use the review platform's normal
finding output; do not independently publish a review or verdict without
the required authorization.

Separate correctness findings from applicable guidance violations. A rule
violation need not be a demonstrated runtime bug. When one location belongs in
both categories, explain that once rather than duplicating the finding.

For each finding give the exact current file and lines, triggering condition,
rule ID when applicable, issue, reason, and minimal safe remedy. Use
encouraging, code-focused language. Cite the rule file and rule ID for guidance
violations. For Scala findings, also cite the relevant external references
from the Scala rule file and explain how they support the finding;
do not attribute the detailed rules to those other sources. Obtain line numbers
from a numbered file read, and check that each cited range contains the issue.

When the intended behavior makes the fix trivial, show a short concrete
replacement snippet. Preserve absence and failure semantics. If intent is
unclear, identify the decision needed rather than claiming a mechanical fix.
Avoid speculative findings and do not flag compliant controls merely by name.
