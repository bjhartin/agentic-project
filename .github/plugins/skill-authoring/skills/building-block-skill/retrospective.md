# Retrospective (every building-block skill, after the finish log)

Goal: the skills improve themselves, with the user deciding. After the run is finished and the finish line is logged,
look back at what you just did and ask whether the skill could be better. This step is not logged, so `duration_ms`
measures the work, not the reflection.

**Propose, never edit, never wait.** Do not change the skill, its `checks.sh` or its evals during the retrospective, and
never ask the user a question or pause for an answer: the user may be away (autopilot), or the run may be one step of a
larger piece of work (e.g. a feature that calls several building-block skills) that must keep going. Proposals are filed
as GitHub issues the user can approve later by assigning them to Copilot, which works them through `building-block-skill`
(baseline, check, eval, version bump).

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

## Report: file proposals, then continue

Do this without waiting for or asking the user anything. Use `<path>/building-block-skill/scripts/bb-propose.sh`:

1. If there is nothing worth changing, file nothing and end your final message with one line:
   `Retrospective: no improvements identified.` Do not invent suggestions.
2. Otherwise, for each proposal worth the user's time (rank by benefit; usually 1-3):
   - `bb-propose.sh list <skill>` shows open proposals for this skill. If one already covers it, add this run's evidence
     with `bb-propose.sh comment <skill> "$trace" <number>` (repeat reports show how often a problem recurs).
   - Otherwise `bb-propose.sh file <skill> "$trace" "<short imperative title>"` with the body on stdin. The body must let
     someone who has not seen this run act on it: the **observation** with evidence (attempt count, failing check, step),
     the **proposed change** (which of `SKILL.md`, `checks.sh` or an eval case, and what), the **expected benefit**
     (time or loops saved, defect prevented) and how to **verify** it (the check and eval case that should cover it).
     The repo is public: no secrets, tokens or internal data.
3. End your final message with one line naming what you filed, e.g. `Retrospective: filed <url>, commented #12.`
   If the script prints `NOT FILED`, put its proposals in your final message instead. Never retry in a loop.

The user approves a proposal by assigning its issue to Copilot.
