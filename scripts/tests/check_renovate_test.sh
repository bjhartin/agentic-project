#!/usr/bin/env bash
# bashunit tests for scripts/check-renovate.sh: a good tree passes, each kind of drift fails.
# Run: bashunit scripts/tests/check_renovate_test.sh

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/check-renovate.sh"

set_up() {
  T="$(mktemp -d)"
  mkdir -p "$T/scripts" "$T/.github/workflows" "$T/.devcontainer" "$T/project" "$T/infra/x"
  cat > "$T/scripts/install-tools.sh" <<'EOF'
# renovate: datasource=github-releases depName=jqlang/jq
JQ_VERSION=1.7.1
install_npm_tools() { npm install -g "renovate@${RENOVATE_VERSION}"; }
apt_install unzip
EOF
  cat > "$T/.github/workflows/w.yml" <<'EOF'
    runs-on: ubuntu-24.04
      - uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4.4.0
EOF
  echo 'FROM img:1@sha256:abc' > "$T/.devcontainer/Dockerfile"
  touch "$T/build.sbt" "$T/project/plugins.sbt" "$T/project/build.properties" "$T/.scalafmt.conf" "$T/apm.yml" "$T/infra/x/versions.tf"
  cat > "$T/report.json" <<'EOF'
{"repositories":{"local":{"packageFiles":{
 "regex":[{"packageFile":"scripts/install-tools.sh","deps":[{"depName":"jqlang/jq"}]}],
 "sbt":[{"packageFile":"build.sbt","deps":[{"depName":"a"}]},{"packageFile":"project/plugins.sbt","deps":[{"depName":"b"}]},{"packageFile":"project/build.properties","deps":[{"depName":"c"}]}],
 "scalafmt":[{"packageFile":".scalafmt.conf","deps":[{"depName":"scalafmt"}]}],
 "apm":[{"packageFile":"apm.yml","deps":[{"depName":"s","skipReason":"unversioned-reference"}]}],
 "dockerfile":[{"packageFile":".devcontainer/Dockerfile","deps":[{"depName":"img"}]}],
 "github-actions":[{"packageFile":".github/workflows/w.yml","deps":[{"depName":"actions/checkout"}]}],
 "terraform":[{"packageFile":"infra/x/versions.tf","deps":[{"depName":"datadog"}]}]}}}}
EOF
}

tear_down() { rm -rf "$T"; }

run_check() { CHECK_ROOT="$T" RENOVATE_REPORT="$T/report.json" "$SCRIPT" 2>&1; }

edit_report() { jq "$1" "$T/report.json" > "$T/r2" && mv "$T/r2" "$T/report.json"; }

test_good_tree_passes() {
  assert_contains "OK: every dependency is pinned" "$(run_check)"
}

test_unannotated_version_pin_fails() {
  echo 'YQ_VERSION=4.44.3' >> "$T/scripts/install-tools.sh"
  assert_contains "has no # renovate: annotation" "$(run_check)"
}

test_annotated_pin_missing_from_report_fails() {
  edit_report '.repositories.local.packageFiles.regex[0].deps=[]'
  assert_contains "annotated pin 'jqlang/jq' not detected" "$(run_check)"
}

test_latest_fails() {
  echo 'curl https://x/releases/latest/download/y' >> "$T/scripts/install-tools.sh"
  assert_contains "floats (latest)" "$(run_check)"
}

test_unpinned_npm_install_fails() {
  echo 'npm install -g foo' >> "$T/scripts/install-tools.sh"
  assert_contains "unpinned npm package" "$(run_check)"
}

test_mixed_pinned_and_unpinned_npm_install_fails() {
  echo 'npm install -g "a@${A_VERSION}" "@redocly/cli" "b@1.2.3"' >> "$T/scripts/install-tools.sh"
  local out; out="$(run_check)"
  assert_contains "unpinned npm package (need name@x.y.z or name@\${VAR}): @redocly/cli" "$out"
  assert_not_contains "b@1.2.3" "$out"
}

test_floating_npx_forms_fail() {
  local f
  for f in 'npx --yes redocly build-docs' 'npx --yes "@redocly/cli" build-docs' 'npx @redocly/cli@2 build-docs' 'npm exec -p foo@latest -- foo' 'npm install -g -- foo' 'npm exec -- @redocly/cli build-docs'; do
    echo "        $f" > "$T/.github/workflows/n.yml"
    assert_contains "unpinned npm package" "$(run_check)"
  done
}

test_pinned_npx_passes() {
  echo '        npx --yes "@redocly/cli@${REDOCLY_CLI_VERSION}" build-docs a.yaml --output b' >> "$T/.github/workflows/w.yml"
  assert_contains "OK: every dependency is pinned" "$(run_check)"
}

test_unpinned_apt_package_fails() {
  echo 'apt_install jq' >> "$T/scripts/install-tools.sh"
  assert_contains "unpinned apt package" "$(run_check)"
}

test_unpinned_action_fails() {
  echo '      - uses: actions/setup-node@v4' >> "$T/.github/workflows/w.yml"
  assert_contains "action not pinned to a commit SHA" "$(run_check)"
}

test_latest_runner_fails() {
  echo '    runs-on: ubuntu-latest' >> "$T/.github/workflows/w.yml"
  assert_contains "floating runner" "$(run_check)"
}

test_image_without_digest_fails() {
  echo 'FROM img:1' > "$T/.devcontainer/Dockerfile"
  assert_contains "base image not pinned by digest" "$(run_check)"
}

test_unmanaged_file_fails() {
  edit_report 'del(.repositories.local.packageFiles.terraform)'
  assert_contains "infra/x/versions.tf is not managed by Renovate" "$(run_check)"
}

test_updates_flag_lists_proposed_bumps() {
  edit_report '.repositories.local.packageFiles.sbt[0].deps[0].currentValue="1.0" | .repositories.local.packageFiles.sbt[0].deps[0].updates=[{"newVersion":"2.0"}]'
  assert_contains "build.sbt" "$(CHECK_ROOT="$T" RENOVATE_REPORT="$T/report.json" "$SCRIPT" --updates 2>&1 | grep -A3 'proposed updates')"
}

test_unexpected_skip_reason_fails() {
  edit_report '.repositories.local.packageFiles.sbt[0].deps[0].skipReason="invalid-version"'
  assert_contains "skipped by Renovate" "$(run_check)"
}

test_disabled_tool_fails() {
  edit_report '.repositories.local.packageFiles.regex[0].deps[0].skipReason="disabled"'
  assert_contains "skipped by Renovate" "$(run_check)"
}

test_disabled_terraform_required_version_passes() {
  edit_report '.repositories.local.packageFiles.terraform[0].deps += [{"depName":"hashicorp/terraform","depType":"required_version","skipReason":"disabled"}]'
  assert_contains "OK: every dependency is pinned" "$(run_check)"
}

test_pinned_installs_after_option_terminator_pass() {
  echo 'npm install -g -- a@1.2.3; npm install -g b@1.2.3' >> "$T/scripts/install-tools.sh"
  assert_contains "OK: every dependency is pinned" "$(run_check)"
}
