# Building blocks

How the building-block skills depend on each other. An arrow `A --> B` means B is built from what A defines, so A comes first.

```mermaid
flowchart LR
  spec["behavior-spec"]
  dev["dev-environment"]
  contract["openapi-contract"]
  models["scala-models"]
  algebra["scala-algebra"]
  http4s["scala-http4s"]

  dev --> spec
  dev --> contract
  dev --> models
  dev --> algebra
  dev --> http4s
  contract --> algebra
  contract --> models
  contract --> http4s
  spec --> algebra
  spec --> contract
  models --> algebra
  models --> http4s
  algebra --> http4s

  click dev href "building-blocks/dev-environment.md"
  click spec href "building-blocks/behavior-spec.md"
  click contract href "building-blocks/openapi-contract.md"
  click models href "building-blocks/scala-models.md"
  click algebra href "building-blocks/scala-algebra.md"
  click http4s href "building-blocks/scala-http4s.md"
```

Click a box to open that block's doc.

- **dev-environment** is the container, launcher and tool installer every other block is built and tested in; it comes first.
- **contract** is the source of truth for operations, schemas and errors; the spec drives it.
- **behavior-spec** states what the service does in domain language; the algebra implements those rules.
- **models** and **algebra** feed **http4s**, which serves the contract over the algebra; `@op:<operationId>` tags tie each scenario to a contract operation.

Each block doc lists the skill definition, checks, Datadog executions, evals, changelog, PRs and self-improvement issues. PRs carry a `skill:<name>` label; self-improvement issues carry `skill-improvement` and `skill:<name>`. See `docs/handoff.md` for the order to run the skills and `docs/approach.md` for how each is measured.
