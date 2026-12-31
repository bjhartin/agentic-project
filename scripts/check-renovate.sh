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

# manager<TAB>file<TAB>depName<TAB>skipReason<TAB>depType
deps="$(jq -r '.repositories[].packageFiles | to_entries[] | .key as $m | .value[] | .packageFile as $f
  | .deps[] | [$m, $f, .depName, (.skipReason // ""), (.depType // "")] | @tsv' "$report")"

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
  grep -nE 'apt_install [a-z]' scripts/install-tools.sh | grep -vE 'apt_install unzip$' \
    | sed 's/^/FAIL: install-tools.sh unpinned apt package (only unzip allowed): /' | grep . && FAILS=$((FAILS + 1))
}
grep -nE 'uses: [^@]+@' .github/workflows/*.yml 2>/dev/null | grep -vE '@[0-9a-f]{40}( |$)' \
  | sed 's/^/FAIL: action not pinned to a commit SHA: /' | grep . && FAILS=$((FAILS + 1))
grep -nE 'runs-on:.*(latest)' .github/workflows/*.yml 2>/dev/null \
  | sed 's/^/FAIL: floating runner: /' | grep . && FAILS=$((FAILS + 1))
# every npm package argument (npm install/i/add: all; npx/npm exec: the executed one, or -p/--package)
# must be name@<exact x.y.z> or name@${VAR}
npm_files=$(ls scripts/*.sh .github/workflows/*.yml 2>/dev/null | grep -vE '^scripts/check-renovate\.sh$')
[ -n "$npm_files" ] && {
  # shellcheck disable=SC2086
  npm_bad="$(awk '
    function check(tok,   t) {
      t = tok; gsub(/["\x27]/, "", t)
      if (t !~ /^@?[a-z0-9._~-]+(\/[a-z0-9._~-]+)?@([0-9]+\.[0-9]+\.[0-9]+([-+][A-Za-z0-9.+-]+)?|\$\{[A-Za-z0-9_]+\})$/)
        printf "FAIL: %s:%d: unpinned npm package (need name@x.y.z or name@${VAR}): %s\n", FILENAME, FNR, t
    }
    /^[[:space:]]*#/ { next }
    {
      line = $0; gsub(/[;|&]+/, " ; ", line)
      n = split(line, w, /[[:space:]]+/); mode = ""; seen = 0; dd = 0
      for (i = 1; i <= n; i++) {
        t = w[i]
        if (t == ";") { mode = ""; dd = 0; continue }
        if (mode == "") {
          if (t == "npx") { mode = "exec"; seen = 0 }
          else if (t == "npm" && w[i+1] ~ /^(install|i|add)$/) { mode = "install"; i++ }
          else if (t == "npm" && w[i+1] == "exec") { mode = "exec"; seen = 0; i++ }
          continue
        }
        if (t == "--") { dd = 1; continue }
        if (!dd && (t == "-p" || t == "--package")) { check(w[++i]); seen = 1; continue }
        if (!dd && t ~ /^--package=/) { sub(/^--package=/, "", t); check(t); seen = 1; continue }
        if (!dd && t ~ /^-/) continue
        if (mode == "install") check(t)
        else if (!seen) { check(t); seen = 1 }
      }
    }
  ' $npm_files)"
  [ -n "$npm_bad" ] && { echo "$npm_bad"; FAILS=$((FAILS + 1)); }
}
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
bad_skips="$(printf '%s\n' "$deps" | awk -F'\t' '$4 != "" && $4 != "github-token-required" && $4 != "unspecified-version" && $4 != "unversioned-reference" && !($4 == "disabled" && $1 == "terraform" && $5 == "required_version")')"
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
