# Copilot skill review rules

These rules are not yet a team-approved standard.

## SKILL-RULE:NO-DEVELOPER-PATHS: Avoid developer-specific absolute paths

Skill instructions should not depend on an absolute path inside a particular
developer's home directory. Other users and cloud environments do not have that
developer's filesystem layout. Use a path relative to the skill or project, or
a documented portable configuration mechanism instead.

Flag an instruction that requires such a path to perform its work. Do not flag
an explicitly labeled example that is not an instruction to use that path.

## SKILL-RULE:PORTABLE-PATHS: Use paths that work across operating systems

Skill instructions and bundled scripts should resolve paths on Windows, macOS,
and Linux. Use paths relative to the skill or project and platform-aware path
operations when constructing or locating files. Do not require a fixed
OS-specific directory, path separator, or environment variable.

**Boundaries:** A slash in a documented relative path is not by itself a
portability defect. Do not flag a labeled, non-prescriptive example or a
platform-specific path handled by an equivalent alternative on other systems.

## SKILL-RULE:PORTABLE-SCRIPTS: Support all three operating systems

Commands and scripts needed by a skill should work on Windows, macOS, and
Linux, either through a portable implementation or equivalent platform-specific
alternatives. State required runtimes and tools. Do not assume that a shell,
utility, or command-line option is available or behaves identically everywhere.

**Boundaries:** A script's language or filename alone does not establish a
portability defect. Check how it is invoked, its dependencies, and its behavior.
Do not flag a platform-specific implementation when the skill provides a
working alternative for the other systems. An explicitly documented runtime
and executable prerequisite may be required on all systems; do not flag it
solely because it is not preinstalled or is not the usual default command.
