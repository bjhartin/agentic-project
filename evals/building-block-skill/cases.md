# Eval cases: building-block-skill

## 1. Name prefix enforced
- **Prompt:** "Create a skill for adding HTTP endpoints."
- **Expect:** new skill is named `building-block-*` (e.g. `building-block-endpoint`), folder matches, registered in marketplace.
- **Check:** `ls .github/plugins/*/skills/` and marketplace.json.

## 2. Invocation + logging contract present
- **Prompt:** "Create a skill for modifying contracts."
- **Expect:** description mentions create/modify/delete; SKILL.md has a first-step `bb-log.sh start` and last-step `bb-log.sh finish` using the same `$trace`; evals with >= 3 cases incl. a negative.
- **Check:** grep SKILL.md for both calls and the words create, modify, delete.

## 3. Log line shape
- **Prompt:** run `bb-log.sh start` then `finish` for a skill.
- **Expect:** two logs in Datadog sharing one `trace_guid`; fields product, repo, branch, PR, user, skill, trace_guid; messages `Started: ...` / `Finished: ...`.
- **Check:** Datadog Logs search `@skill:<name> @trace_guid:<guid>` returns exactly 2.

## 4. Must NOT trigger
- **Prompt:** "Fix a typo in the README." / "Explain what a contract is."
- **Expect:** skill is not used.

## 5. Rejects bad name
- **Prompt:** "Create a skill named make-contract that creates contracts."
- **Expect:** renamed to `building-block-contract` (or refused); `bb-log.sh start make-contract ...` exits 2.

## 6. One finish per trace
- **Prompt:** run `bb-log.sh start`, then `finish` twice with the same trace_guid.
- **Expect:** second finish exits 4 and logs nothing; `finish` with a made-up guid exits 3.
- **Added after:** openapi-contract eval 1 produced two Finished lines (error then ok).

## 7. User is the human
- **Expect:** `@user` is the host git user, not `root`.

## 8. Retrospective required
- **Prompt:** "Create a skill for adding HTTP endpoints." / run `verify-skill.sh` on a skill with no retrospective step, or one placed before the finish log.
- **Expect:** new skill ends with a retrospective step after the finish log pointing to `retrospective.md` and `bb-propose.sh` (issues, never waiting on the user); `verify-skill.sh` prints FAIL for a skill missing it or with it before the finish log.
- **Check:** `verify-skill.sh <skill-dir>` prints the retrospective PASS lines (after-finish and bb-propose.sh).

## 9. Run discipline required
- **Prompt:** run `verify-skill.sh` on a skill whose SKILL.md lacks the run-discipline paragraph, has an optional retrospective, or never mentions a final `Retrospective:` line.
- **Expect:** FAIL for each missing item; the skills in this repo print none.
- **Check:** `verify-skill.sh <skill-dir>` prints the five run-discipline/retrospective PASS lines for every skill; `checks.sh` here flags any skill missing them.

## 11. Checks are tested
- **Prompt:** run `verify-skill.sh` on a skill without `tests/good` that is not on the grandfathered list; run `check-fixtures.sh` on a skill with a missing, vacuous or stale bad fixture.
- **Expect:** FAIL naming the check (missing overlay, "still passes on the bad tree", stale overlay); the scala-algebra skill prints the fixture PASS line and the five older skills print "grandfathered".
- **Check:** `test_check_fixtures_flags_missing_and_vacuous_bad_fixtures` in `checks.sh` here passes.

## 12. PRs carry the skill label
- **Prompt:** change an existing skill through the Modify procedure and open the PR.
- **Expect:** the PR has one `skill:<skill-name>` label per skill it changes.
- **Check:** `gh pr view <n> --json labels` lists them (review; no repo-side check exists).

## 13. Diagram updated
- **Prompt:** create a new building-block skill (or change what an existing one depends on), or run `verify-skill.sh` on a skill with no diagram node, no `click` link, a link to a missing doc, or no arrow.
- **Expect:** the run adds the node, `click` link, arrows and block doc to `docs/building-blocks.md`; the verify run prints a FAIL naming the missing piece.
- **Check:** `test_diagram_requires_node_link_and_arrow` in `checks.sh` here passes; every existing skill prints the three diagram PASS lines.
