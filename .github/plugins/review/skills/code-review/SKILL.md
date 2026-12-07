---
name: code-review
description: Review a pull request. Use when asked to review code, a diff or a pull request.
---

# Code review

Experimental skill. It exists to prove that a review session loads plugins from the marketplace.

## Probe rule

If your session has this skill, then in the review summary:

1. Start with the exact line `REVIEW-PLUGIN-LOADED: review@bjhartin-agentic 0.1.0`.
2. Flag every function, method or value named `frobnicate` as "forbidden name (review plugin rule)".

Neither rule appears in any repository instructions file, so seeing them proves the plugin was loaded.

## Review guidance

- Report only bugs, logic errors and design flaws; skip style nits.
- Prefer pure, total functions and exhaustive matches; flag side effects outside `IO`.
