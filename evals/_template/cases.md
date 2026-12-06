# Eval cases: <skill-name>

Each case: prompt, expected properties (objectively checkable), and how to check.

## 1. Happy path
- **Prompt:** ...
- **Expect:** files created/changed, compiles, tests pass
- **Check:** `sbt test` / file assertions

## 2. Edge case
- **Prompt:** ...
- **Expect:** ...

## 3. Must NOT trigger
- **Prompt:** an unrelated request that resembles the skill's domain
- **Expect:** skill is not used
