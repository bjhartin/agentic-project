---
applyTo: "**/*.scala,**/*.sbt"
---

# Scala rules (apply with every skill)

CI compiles with fatal warnings (`SBT_TPOLECAT_CI=true`), so an unused import or a discarded value fails the build.
Write Scala that is warning-free the first time:

- Import only what the file uses. Prefer explicit imports; use a wildcard such as `cats.syntax.all.*` only when the file uses that syntax.
- Never discard a value. Every statement-position expression must be `Unit`.
- ScalaTest: `assert(...)` returns an `Assertion`. A test body may contain only one, as its final expression. Combine several checks, for example `assert(a == x && b == y)`.
- Don't leave unused parameters, locals, or private members.
- Wartremover bans `var`, `null`, `throw`, `return`, `asInstanceOf`, `isInstanceOf` and mutable collections.

After you create or change any `.scala` or `.sbt` file, run `scripts/scala-lint.sh` (inside the devcontainer) and fix everything it lists. It reports all main and test warnings in one pass. Do this before running a skill's `checks.sh`.
