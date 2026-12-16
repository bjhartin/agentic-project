---
name: streaming-data-scala-coding
description: Implement, modify, or refactor Scala code and tests using the Scala guidelines. Use for Scala features, bug fixes, refactoring, and test helpers.
---

# Scala coding

Read `references/scala-rules.md` relative to this skill before making changes.
The rules are not yet a team-approved standard. If the
reference is unavailable, report that rather than claiming it was applied.

Implement the requested behavior with small, clear code and focused tests.
Apply the rules to production and test code while preserving existing
contracts and keeping changes within the task. Run affected tests using the
repository's build tools. Before pushing in a Scala repository, run
`sbt scalafmtAll` (or use the configured sbt wrapper) and commit the formatting
changes. Report any checks not run.
