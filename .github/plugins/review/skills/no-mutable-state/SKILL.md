---
name: no-mutable-state
description: Code review rule - flag var and mutable collections in main Scala sources.
---

# No mutable state

When reviewing Scala under `src/main`, report every `var` and every
`scala.collection.mutable` use as a defect. Use `Ref` or immutable data. Begin the
comment with `SKILL-C-LOCALCOMMIT`.
