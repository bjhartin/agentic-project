#!/usr/bin/env bash
# Local proof that every dependency is pinned and seen by Renovate.
# Runs `renovate --platform=local` (no token, opens no PRs) and fails when:
#   - a *_VERSION pin has no `# renovate:` annotation, or an annotated pin is not detected
#   - something floats (latest, unversioned npm install, unpinned action/image/runner, apt package)
#   - a managed file kind is absent from the Renovate report, or a dependency is skipped for an
#     unexpected reason
# Usage: check-renovate.sh [--updates]   (--updates also prints the bumps Renovate would propose;
#   needs a GitHub token in GITHUB_COM_TOKEN or GH_TOKEN for version lookups)
# Env: CHECK_ROOT (tree to check, default repo root), RENOVATE_REPORT (use this report, skip running).
set -uo pipefail

SHOW_UPDATES=0
[ "${1:-}" = "--updates" ] && SHOW_UPDATES=1

ROOT="${CHECK_ROOT:-$(git rev-parse --show-toplevel)}"
cd "$ROOT"

FAILS=0
fail() { echo "FAIL: $*"; FAILS=$((FAILS + 1)); }
warn() { echo "WARN: $*"; }

report="${RENOVATE_REPORT:-}"
if [ -z "$report" ]; then
  report="$(mktemp)"
  trap 'rm -f "$report"' EXIT
  [ "$SHOW_UPDATES" -eq 1 ] && export GITHUB_COM_TOKEN="${GITHUB_COM_TOKEN:-${GH_TOKEN:-}}"
  [ "$SHOW_UPDATES" -eq 1 ] && [ -z "${GITHUB_COM_TOKEN:-}" ] && warn "no GITHUB_COM_TOKEN/GH_TOKEN: GitHub-hosted pins will show no updates"
  LOG_LEVEL=error renovate --platform=local --report-type=file --report-path="$report" >/dev/null 2>&1 \
    || { echo "FAIL: renovate did not run (is it on PATH?)"; exit 1; }
fi

# manager<TAB>file<TAB>depName<TAB>skipReason
deps="$(jq -r '.repositories[].packageFiles | to_entries[] | .key as $m | .value[] | .packageFile as $f
  | .deps[] | [$m, $f, .depName, (.skipReason // "")] | @tsv' "$report")"

pin_files=$(ls scripts/install-tools.sh .github/workflows/*.yml 2>/dev/null)

# 1. every annotation is detected; every *_VERSION assignment is annotated
for f in $pin_files; do
  while IFS= read -r name; do
    printf '%s\n' "$deps" | awk -F'\t' -v f="$f" -v n="$name" '$1=="regex" && $2==f && $3==n {found=1} END {exit !found}' \
      || fail "$f: annotated pin '$name' not detected by the Renovate regex manager"
  done < <(sed -n 's/^[[:space:]]*# renovate: .*depName=\([^ ]*\).*/\1/p' "$f")
  awk -v f="$f" '
    /^[[:space:]]*[A-Z0-9_]+_VERSION[=:]/ && prev !~ /# renovate:/ { printf "FAIL: %s:%d: %s has no # renovate: annotation\n", f, NR, $1; bad=1 }
    { prev = $0 } END { exit bad }' "$f" || FAILS=$((FAILS + 1))
done

# 2. nothing floats
[ -f scripts/install-tools.sh ] && {
  grep -n 'latest' scripts/install-tools.sh | sed 's/^/FAIL: install-tools.sh floats (latest): /' | grep . && FAILS=$((FAILS + 1))
  grep -nE 'npm install' scripts/install-tools.sh | grep -vE '@\$\{[A-Z_]+\}' \
    | sed 's/^/FAIL: install-tools.sh unpinned npm install: /' | grep . && FAILS=$((FAILS + 1))
  grep -nE 'apt_install [a-z]' scripts/install-tools.sh | grep -vE 'apt_install unzip$' \
    | sed 's/^/FAIL: install-tools.sh unpinned apt package (only unzip allowed): /' | grep . && FAILS=$((FAILS + 1))
}
grep -nE 'uses: [^@]+@' .github/workflows/*.yml 2>/dev/null | grep -vE '@[0-9a-f]{40}( |$)' \
  | sed 's/^/FAIL: action not pinned to a commit SHA: /' | grep . && FAILS=$((FAILS + 1))
grep -nE 'runs-on:.*(latest)' .github/workflows/*.yml 2>/dev/null \
  | sed 's/^/FAIL: floating runner: /' | grep . && FAILS=$((FAILS + 1))
grep -nE '(npx|npm exec)[^|]*@[a-z/-]+( |$)' .github/workflows/*.yml scripts/*.sh 2>/dev/null \
  | sed 's/^/FAIL: unpinned npx: /' | grep . && FAILS=$((FAILS + 1))
grep -nE '^FROM ' .devcontainer/Dockerfile 2>/dev/null | grep -v '@sha256:' \
  | sed 's/^/FAIL: base image not pinned by digest: /' | grep . && FAILS=$((FAILS + 1))

# 3. managed file kinds appear in the report
expect() { # manager file
  printf '%s\n' "$deps" | awk -F'\t' -v m="$1" -v f="$2" '$1==m && $2==f {found=1} END {exit !found}' \
    || fail "$2 is not managed by Renovate ($1 manager reports nothing for it)"
}
for f in build.sbt project/plugins.sbt project/build.properties; do [ -f "$f" ] && expect sbt "$f"; done
[ -f .scalafmt.conf ] && expect scalafmt .scalafmt.conf
[ -f apm.yml ] && expect apm apm.yml
[ -f .devcontainer/Dockerfile ] && expect dockerfile .devcontainer/Dockerfile
for f in .github/workflows/*.yml; do [ -f "$f" ] && expect github-actions "$f"; done
for f in infra/*/versions.tf; do [ -f "$f" ] && expect terraform "$f"; done

# 4. skip reasons: github-token-required is local-only noise; provider usage blocks have no version
bad_skips="$(printf '%s\n' "$deps" | awk -F'\t' '$4 != "" && $4 != "github-token-required" && $4 != "unspecified-version" && $4 != "unversioned-reference" && $4 != "disabled"')"
[ -z "$bad_skips" ] || fail "dependencies skipped by Renovate: $(printf '%s' "$bad_skips" | tr '\t\n' ' :')"
printf '%s\n' "$deps" | awk -F'\t' '$1=="apm" && $4=="unversioned-reference"' | grep -q . \
  && warn "apm.yml pins skills by commit SHA; Renovate cannot bump them until the plugins have release tags"

if [ "$SHOW_UPDATES" -eq 1 ]; then
  echo "--- proposed updates (manager, file, dependency, current -> new) ---"
  jq -r '.repositories[].packageFiles | to_entries[] | .key as $m | .value[] | .packageFile as $f | .deps[]
    | select((.updates // []) | length > 0)
    | [$m, $f, .depName, .currentValue, ((.updates | map(.newVersion // .newValue // .newDigest) | join(", ")))] | @tsv' "$report" \
    | sort | column -t -s "$(printf '\t')"
fi

if [ "$FAILS" -eq 0 ]; then echo "OK: every dependency is pinned and detected by Renovate"; else echo "$FAILS problem(s)"; exit 1; fi
