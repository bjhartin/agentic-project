---
name: building-block-scala-algebra
description: Create, modify or delete the hand-written Scala 3 tagless-final algebra (service trait, error enum, interpreter, repository) for an OpenAPI contract, e.g. OrderService[F], OrderError, OrderRepository[F]. Use whenever the agent is about to add, change, rename or remove a service operation, its domain errors, its interpreter or its storage algebra. Not for editing the contract, the generated models/templates, the http4s endpoint or the fake. Logs the run to Datadog.
---

# building-block-scala-algebra

An **algebra** is what the outside world's `A => F[B]` calls become inside the type system. One algebra per contract (service), one method per `operationId`. Models come from `building-block-scala-models` (generated, package `<pkg>.models`); the contract comes from `building-block-openapi-contract`. A new operation means: contract first, then this skill.

## Conventions (packaging and naming; stated, not assumed)
- Package `com.bjhartin.<service>` (lowercase, e.g. `com.bjhartin.orders`), under `src/main/scala/com/bjhartin/<service>/`. Generated models live in `com.bjhartin.<service>.models`.
- One top-level type per file, file named after it:
  - `<Service>Service.scala`: `trait <Service>Service[F[_]]` plus its companion holding the interpreter (e.g. `OrderService`).
  - `<Service>Error.scala`: `enum <Service>Error` (a sealed ADT as a Scala 3 enum; cases carry data, e.g. `NotFound(id: UUID)`, `AlreadyShipped(id: UUID)`).
  - `<Entity>Repository.scala`: `trait <Entity>Repository[F[_]]` plus companion with `inMemory[F[_]: Functor: Ref.Make]: F[<Entity>Repository[F]]`.
- Method names equal the contract `operationId` (camelCase), one method each. The `endpoint_version` header is a routing concern, not part of the algebra.
- Every method returns `F[Either[<Service>Error, B]]`; `F`'s own error channel is for unexpected failures only. Errors map to status codes at the edge (endpoint skill).
- Interpreter: `object <Service>Service { def apply[F[_]: MonadThrow: ...](repo: <Entity>Repository[F]): <Service>Service[F] }`. `F` stays abstract; require the weakest capability that works (`MonadThrow` minimum; add `Clock`, `UUIDGen`, etc. as needed). Never mention `IO` in algebras, interpreters or repositories (tests and `Main` choose `IO`).
- Storage is a separate algebra injected into the interpreter, with a first `Ref`-backed in-memory implementation. Repository methods say what they do and are atomic: `find`, `insert` (reports whether it was new), `update(id)(f)` (one `Ref.modify`, never find-then-replace), `remove`. No blind `save`/`upsert`/`put` unless the contract has an upsert operation.
- The algebra receives **already-valid** inputs: payload validity (patterns, ranges, exclusivity, cross-field rules) is the models layer (opaque types, `oneOf`, `Validator`), enforced at decode. The interpreter never re-validates a payload; if you want to, the contract or validator is missing a rule, so change those first.
- Algebra errors are only what needs the resource or state: `NotFound(id)`, `Conflict`-style cases (already shipped, duplicate, insufficient credit). They carry structured data (ids, the offending state as an enum or case class), never a lone `String`. If a payload-level violation must be reported alongside, reuse `Violation(field, message)` from the models package.
- Order of failures in an operation: `NotFound` first (does the resource exist?), then state rules.

## Test pattern (property tests with generated Arbitraries)
Library gotchas that otherwise cost several compile-fix loops:
- `PropF` is `org.scalacheck.effect.PropF` (scalacheck-effect). `PropF.forAllF` has no implicit conversion from `F[Boolean]` or `F[Assertion]`; wrap the result with `PropF.boolean[IO]`.
- End each property body with **one boolean expression** (`a == x && b == y`). Multi-statement `yield` blocks of scalatest assertions fail under tpolecat (discarded `Assertion`).
- Generated `Arbitraries` are valid by construction (opaque types, validators in the models layer). Do not map them into valid inputs; only constrain state, e.g. `.map(_.copy(status = OrderStatus.Pending))`. Test invalid inputs with plain examples.
- `IO` has no `withFilter`, so `for { (a, b) <- ioTuple }` and `case (a, b) <- ...` do not compile. Return a small case-class fixture (`final case class Fixture(order: Order, id: UUID)`) from the setup `IO` and read its fields, rather than destructuring tuples in an `IO` for-comprehension.
- Put this helper once at `src/test/scala/com/bjhartin/testing/PropertyIO.scala` and mix it into every spec (`AsyncFreeSpec with AsyncIOSpec with PropertyIO`). A check compiles this exact block, so keep it compilable:

```scala
package com.bjhartin.testing

import cats.effect.IO
import org.scalacheck.{Gen, Test}
import org.scalacheck.effect.PropF
import org.scalatest.Assertion
import org.scalatest.matchers.should.Matchers

trait PropertyIO extends Matchers:
  def property(prop: PropF[IO]): IO[Assertion] =
    prop.check().map(result => (result.status == Test.Passed) shouldBe true)

  def forAllIO[A](g: Gen[A])(f: A => IO[Boolean]): PropF[IO] =
    PropF.forAllF(g)(a => f(a).map(PropF.boolean[IO]))

  def forAllIO[A, B](ga: Gen[A], gb: Gen[B])(f: (A, B) => IO[Boolean]): PropF[IO] =
    PropF.forAllF(ga, gb)((a, b) => f(a, b).map(PropF.boolean[IO]))
```

Usage: `"createOrder returns a pending order" in property(forAllIO(validOrder) { n => svc.createOrder(n).map(_.exists(_.status == OrderStatus.Pending)) })`.

Let `BB=.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-log.sh` and `SKILL=building-block-scala-algebra`.

**Run discipline (measured; earlier runs broke it):** the very first tool call of a run is the start log (step 1), before you read any file or write anything, so `duration_ms` covers the real work. Run start, checks and finish as three separate commands, never chained in one. Never run `checks.sh` without a real `"$trace"`.

1. **Start log:** `trace=$($BB start $SKILL "<Creating|Modifying|Deleting> scala algebra: <change>")`. Use this one `$trace` for the whole run.
2. Read `contracts/openapi/<service>.yaml` for the operations, and the generated models. Make the change under `src/main` and `src/test` following the conventions above; ask nothing about what the conventions already decide.
3. Run `.github/plugins/building-blocks/skills/building-block-scala-algebra/checks.sh "$trace"`. On failure, fix and re-run until it passes. checks.sh logs each failed run itself because you pass it `"$trace"`; do not log failures yourself. Do not log a finish while still iterating.
4. **Finish log, exactly once, after step 3 ends:** `$BB finish $SKILL "<same task text>" "$trace" finished` if checks pass, or `failed` only if you give up and report the failing checks.
5. Report what changed and the `trace_guid`.
6. **Retrospective (required; a run without it is incomplete; after the finish log; nothing is logged):** follow `.github/plugins/skill-authoring/skills/building-block-skill/retrospective.md`: look back at the run for ways this skill could be faster (redone work, parallelizable steps, unbatched questions, avoidable `verification-failed` loops, slow checks) or better (ambiguous instructions, weak checks, missing eval cases). Propose improvements as GitHub issues with `.github/plugins/skill-authoring/skills/building-block-skill/scripts/bb-propose.sh` (list, then file or comment), never wait for or ask the user, and do not edit the skill yourself. If there are none, say `Retrospective: no improvements identified.` Your final message always ends with one line starting `Retrospective:` (filed issues, or none).
