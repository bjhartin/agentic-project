# Building blocks

How the building-block skills depend on each other. An arrow `A --> B` means B is built from what A defines, so A comes first.

```mermaid
flowchart LR
  spec["behavior-spec<br/>(Gherkin features)"]
  contract["openapi-contract<br/>(OpenAPI)"]
  models["scala-models<br/>(generated types, codecs)"]
  algebra["scala-algebra<br/>(service trait, errors, interpreter)"]
  http4s["scala-http4s<br/>(routes, app, HTTP world)"]

  contract --> algebra
  contract --> models
  contract --> http4s
  spec --> algebra
```

- **contract** is the source of truth for operations, schemas and errors.
- **behavior-spec** states what the service does in domain language; the algebra implements those rules.
- **models** and **algebra** and **http4s** all read the contract; `@op:<operationId>` tags tie each scenario to a contract operation.

Skills live in `.github/plugins/building-blocks/skills/`. See `docs/handoff.md` for the order to run them and `docs/approach.md` for how each is measured.
