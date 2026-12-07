# Retrospective (every building-block skill, after the finish log)

Goal: the skills improve themselves, with the user deciding. After the run is finished and the finish line is logged,
look back at what you just did and ask whether the skill could be better. This step is not logged, so `duration_ms`
measures the work, not the reflection.

**Propose, never edit.** Do not change the skill, its `checks.sh` or its evals during the retrospective. Tell the user;
apply only what they accept, and only through `building-block-skill` (baseline, check, eval, version bump).

## Look for

**Speed** (the project's "fastest feedback loops")
- Redone work: anything repeated or retried that had already succeeded; no use of stored state or caches.
- Serial steps that were independent and could have run in parallel.
- Questions or permission requests that could have been batched into one request up-front.
- Loops: each `verification-failed` attempt is a candidate. What would have caught it sooner or prevented it: clearer
  SKILL.md guidance, a cheaper or earlier check, a template, an example?
- Slow checks: a check that dominated the run when a faster equivalent or a narrower target would do.

**Quality**
- Instructions that were ambiguous, missing or that you had to guess.
- A check that was noisy or flaky, or that missed a defect you noticed.
- Something that went wrong or surprised you that no eval case covers.

## Report to the user

Last thing in your final message, after the normal summary:

- Nothing worth changing: one line, `Retrospective: no improvements identified.` Do not invent suggestions.
- Otherwise, a short numbered list. Each item: what you observed (with evidence: attempt count, which check, which
  step), the proposed change (`SKILL.md`, `checks.sh` or an eval case) and the expected benefit (time or loops saved,
  defect prevented). Rank by benefit and keep it to the few that matter. End by asking which to apply.
