---
name: no-unsafe-run
description: Code review rule - flag unsafeRunSync/unsafeRunAndForget in main Scala sources.
---

# No unsafe IO runs in main code

When reviewing Scala under `src/main`, report every call to `unsafeRunSync`,
`unsafeRunAndForget` or `unsafeToFuture` as a defect. Effects must be run only at the
program edge (`IOApp`). Begin the comment with `SKILL-A-COMMITTED`.
