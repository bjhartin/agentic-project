# Cloud agent toolchain probe

Run on 2026-12-07 in the GitHub Actions cloud agent (`GITHUB_ACTIONS=true`),
directly in the repository, without starting a dev container.

## Tool versions

All commands exited 0.

```text
$ java -version
openjdk version "21.0.13.1" 2026-11-17
OpenJDK Runtime Environment (build 21.0.13.1+2-1-24.04.1-Ubuntu)
OpenJDK 64-Bit Server VM (build 21.0.13.1+2-1-24.04.1-Ubuntu, mixed mode, sharing)

$ sbt --version
sbt version in this project: 1.10.7
sbt runner version: 2.1.2

[info] sbt runner (sbt-the-shell-script) is a runner to run any declared version of sbt.
[info] Actual version of the sbt is declared using project/build.properties for each build.

$ bashunit --version
bashunit - 0.53.0

$ yq --version
yq (https://github.com/mikefarah/yq/) version v4.44.3

$ jq --version
jq-1.7

$ gitleaks version
8.21.2
```

## Compile

`sbt compile` succeeded (exit 0). It generated OpenAPI code and compiled
12 Scala sources.

```text
[info] welcome to sbt 1.10.7 (Ubuntu Java 21.0.13.1)
[info] loading settings for project agentic-project-build from plugins.sbt...
[info] loading project definition from /home/runner/work/agentic-project/agentic-project/project
[info] loading settings for project root from build.sbt...
[info] set current project to agentic-project (in build file:/home/runner/work/agentic-project/agentic-project/)
[info] Executing in batch mode. For better performance use sbt's shell
################################################################################
# Thanks for using OpenAPI Generator.                                          #
# Please consider donation to help us maintain this project 🙏                 #
# https://opencollective.com/openapi_generator/donate                          #
################################################################################
[info] Successfully generated code to /home/runner/work/agentic-project/agentic-project/target/scala-3.3.4/src_managed/main
[info] compiling 12 Scala sources to /home/runner/work/agentic-project/agentic-project/target/scala-3.3.4/classes ...
[info] done compiling
[success] Total time: 8 s, completed Dec 7, 2026, 6:42:22 AM
```

## Behavior-spec checks

`bashunit .github/plugins/building-blocks/skills/building-block-behavior-spec/checks.sh`
succeeded (exit 0): **13 passed, 0 failed**, with 13 assertions passed.

```text
bashunit - 0.53.0 | Tests: 13
Running .github/plugins/building-blocks/skills/building-block-behavior-spec/checks.sh
● set_up_before_script                                                                           3ms
✓ Passed: There are feature files                                                                2ms
✓ Passed: Each file has one feature                                                             12ms
✓ Passed: Each scenario has one when followed by a then                                         12ms
✓ Passed: Every scenario is tagged with an operation                                            12ms
✓ Passed: Scenario names are unique within a feature                                            12ms
✓ Passed: Steps use domain language not http                                                    18ms
✓ Passed: Spec and contract agree on operations                                                 33ms
✓ Passed: No secrets in specs                                                                   23ms
✓ Passed: Cucumber templates are installed unchanged                                             6ms
✓ Passed: Cucumber dependency is declared                                                        5ms
✓ Passed: Step definitions exist                                                                 5ms
✓ Passed: World is acquired per scenario and released                                            6ms
✓ Passed: Steps compile and codec spec passes                                                 14.92s

Tests:      13 passed, 13 total
Assertions: 13 passed, 13 total

 All tests passed
Time taken: 15.16s
```

## Observations

- No requested tool or environment variable was reported missing; no command
  timed out or reported a network block. Network access was not separately tested.
- The sbt runner version (2.1.2) differs from the project sbt version (1.10.7).
- The requested direct `bashunit` invocation did not require a trace GUID. When
  `checks.sh` is executed directly instead, its launcher requires a lowercase
  UUID trace GUID from `bb-log.sh start` for failure attribution.
