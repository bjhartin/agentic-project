# Scala guidance

These six rules guide Scala coding and review; they are not yet a team-approved
standard. Broader principles, including expected-versus-unexpected error policy,
are not enforced here.

## SCALA-RULE:NO-PARTIAL-ACCESSORS: Handle absence explicitly; avoid partial accessors

Do not unwrap Scala `Option` with `.get`, including in tests and fixture helpers.
Avoid collection accessors such as `.head` when the input can be empty. Prefer
total transformations, pattern matching, `fold`, or a semantically valid fallback.
Even a currently present test fixture should use explicit handling rather than
making future missing data fail through a partial accessor.

**Why:** The type exposes absence; partial access hides that possibility behind
a runtime exception. Explicit handling preserves the contract and makes test
failures useful and intentional.

**Boundaries:** This is not a lexical ban on `get`. `Map.get` returns an `Option`;
a domain method named `get` may also be total. Genuine independent optional
fields remain appropriate. `getOrElse` is fine when the fallback means something
in the domain, not when it fabricates a value to hide missing required data.

**Remedies:** Preserve the intended absence contract. Use `map` when absence
should propagate, or match both `Some` and `None` when each needs distinct
handling. Required test setup can match and call the test framework's `fail`
with a useful diagnostic on `None`. Do not replace a production partial
accessor with a synchronous throw, null, a cast, or an invented default.
When an existing effect has an error channel, use that channel if absence is
supposed to fail. Do not invent a new error-channel policy.

For example, an optional transformation can be `value.map(transform)`.
A required MUnit fixture can be:

```scala
value match {
  case Some(found) => found
  case None       => fail("Required fixture was absent")
}
```

## SCALA-RULE:IMMUTABLE-TRANSFORMATIONS: Prefer immutable transformations over avoidable mutable state

When the same behavior can be expressed clearly with Scala collection
transformations or immutable values, do not introduce a mutable variable or
mutable collection as an accumulator. Prefer operations such as `map`, `filter`,
`foldLeft`, or `groupMapReduce`, and keep the collection's input unchanged.

**Why:** Mutation makes results depend on hidden state changes and adds more
behavior for readers and tests to track. Scala's collection API supports
transformations that return results without changing the original collection.

**Boundaries:** This is not a ban on every `var` or mutable collection. Do not
flag mutation that is required by an API or is a justified implementation
choice, and do not demand a more obscure or less readable functional rewrite.
Do not claim a correctness defect merely because a clear implementation uses
local mutation; report an agreed-rule violation with its rationale.

**Remedies:** Replace simple accumulation with a clear collection operation,
preserving ordering, duplicate handling, and other behavior. For example,
replace a mutable integer accumulator over `values` with `values.sum`, or use
`foldLeft` when the accumulation has more specific semantics. Do not change
the method's contract or introduce a fabricated fallback.

## SCALA-RULE:NO-NULL: Avoid `null` in Scala code

Do not use `null` to represent a missing or uninitialized Scala value. Model
optional data with `Option` and keep required values non-null. At Java
interoperability boundaries where an API can return `null`, convert it to
`Option` immediately with `Option(value)` rather than spreading null checks
through Scala code.

**Why:** `null` is outside the Scala `Option` absence model and can cause
runtime null dereferences. `Option` makes absence explicit in the type and
allows it to be handled with ordinary Option operations.

**Boundaries:** Java APIs may use `null` to signal absence. A narrow adapter may
receive or return it when required by that API, but keep the conversion at the
boundary. This rule does not prohibit testing that an adapter correctly handles
a Java null result, nor does it prescribe how a wider system handles failures.

**Remedies:** Use `Option(value)` when importing a possibly-null Java result,
then transform it with `map` or `flatMap`. For example,
`Option(javaMap.get(key)).map(_.trim)` preserves absence while transforming a
present value. Do not replace null with a fabricated default or change the
surrounding API contract without a requirement.

## SCALA-RULE:DISAMBIGUATE-IMPORTS: Use import aliases to clarify conflicting names

When a Scala source file needs types or members with the same simple name from
different packages, use selective imports with descriptive aliases. Refer to
the aliases consistently instead of repeatedly writing fully qualified names
or relying on ambiguous wildcard imports.

**Why:** Aliases make each name's origin and role visible at its uses, while
keeping signatures and expressions readable.

**Boundaries:** This applies when there is an actual naming collision or when
distinct imported names need disambiguation. Do not add aliases for a single,
unambiguous import, shorten names until their meaning is unclear, or treat a
fully qualified name as a correctness defect.

**Remedies:** Alias the colliding imports at the top of the file and use the
aliases throughout. For example:

```scala
import java.util.{Date => UtilDate}
import java.sql.{Date => SqlDate}
```

## SCALA-RULE:INDEPENDENT-TESTS: Keep tests self-contained and independent

Each test should establish the state it needs and produce its result without
depending on another test's execution or mutations. Avoid suite-level mutable
test data whose contents change across tests; create test-local state or use a
fixture that provides fresh state for each test.

**Why:** Tests should be understandable and reliable in isolation. Shared
mutable state can make outcomes depend on test order and make failures
misleading.

**Boundaries:** This rule is about test behavior, not a general prohibition on
mutable production code or test-framework fixtures. Immutable shared values and
resources intentionally shared through a safe suite-level fixture are not
violations. Do not flag a `var` by itself; report a concrete dependency between
tests or mutable test data shared across test cases.

**Remedies:** Initialize the mutable value inside each test or use a
test-local fixture that supplies a fresh value. Preserve the assertions and
resource lifecycle; do not weaken a test or silently reset shared state in a
way that hides cross-test dependencies.

## SCALA-RULE:CONSTRUCTOR-INJECTION: Inject required collaborators through constructor arguments

When a class depends on a collaborator to perform its work, accept that
collaborator as a constructor argument instead of constructing a concrete
implementation inside the class. Keep object wiring at the creation boundary
so callers can supply the implementation the environment or test needs.

**Why:** Constructor injection makes required dependencies explicit and lets
callers substitute implementations without changing the class's behavior.

**Boundaries:** Apply this to actual collaborators, not every value or local
object. A constructor default may preserve an established no-argument
construction contract if callers can still supply another implementation;
do not add a default where no such compatibility need exists. Do not add a
dependency-injection framework, introduce abstractions without a need, or flag
code that has no replaceable collaborator. This rule does not prescribe a
system-wide composition root or configuration mechanism.

**Remedies:** Add a constructor parameter for the collaborator and store and
use that parameter. For new or changeable APIs, construct the concrete
implementation at the call site. If an existing no-argument construction
contract must remain source-compatible, a constructor default may wire its
previous implementation, provided callers can override it; cover both paths
in tests. Preserve behavior and the dependency's contract.

### Public references

The detailed boundaries and remedies above are guidance for this skill, not a
claim that the following references prescribe the same policy.

- [Scala 2.13.18 Option API](https://www.scala-lang.org/api/2.13.18/scala/Option.html)
  documents `get` throwing when empty and total alternatives such as `map`.
- [Scala 2.13.18 Option source](https://github.com/scala/scala/blob/v2.13.18/src/library/scala/Option.scala)
  implements `Option.apply` as `None` for a null argument and `Some` otherwise.
- [MUnit assertions](https://scalameta.org/munit/docs/assertions.html#fail)
  documents deliberate test failures using `fail()`.
- [Scala 2.13 collections](https://docs.scala-lang.org/overviews/collections-2.13/overview.html)
  describes immutable collections and transformations such as `map`.
- [Scala packages and imports](https://docs.scala-lang.org/tour/packages-and-imports.html)
  documents selective imports.
- [MUnit fixtures](https://scalameta.org/munit/docs/fixtures.html)
  distinguishes isolated test-local fixtures from shared suite-local fixtures.
- [Constructor injection](https://martinfowler.com/articles/injection.html)
  describes declaring and supplying dependencies through constructors.
