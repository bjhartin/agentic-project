---
name: contract-change
description: Create or change an API contract (types, codecs, endpoint definitions) in a pure-FP Scala 3 / cats-effect project. Use when adding or modifying contracts or endpoints.
---

# Contract change

Draft. Steps to refine and measure via `evals/`:

1. Identify the contract and its consumers.
2. Model with immutable Scala 3 ADTs; no side effects outside `F[_]`/`IO`.
3. Keep changes backward compatible, or call out the break explicitly.
4. Update tests (munit-cats-effect) and run `sbt test`.
