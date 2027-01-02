#!/usr/bin/env bash
# The one place AWS credentials for local use are produced. Prints short-lived credentials from the HOST's IAM Identity
# Center (SSO) login as `export NAME=value` lines on stdout, for dev.sh to pass to the container as environment only.
# Usage: eval "$(scripts/aws-env.sh)"        (profile: $AWS_SSO_PROFILE, default 'agentic'; log in with `aws sso login`)
# Contract (so CI can swap in OIDC by emitting the same names): AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN
# and AWS_CREDENTIAL_EXPIRATION are all required; AWS_REGION is optional. Credentials without a session token and an
# expiry (long-lived keys) are refused. Nothing is written to disk, and no credential value is ever printed to stderr.
# AWS_ENV_QUIET=1 skips the connectivity probe on failure (dev.sh uses it for commands that do not need credentials).
set -euo pipefail

profile=${AWS_SSO_PROFILE:-agentic}
here=$(cd "$(dirname "$0")" && pwd)
fail() {
  echo "aws-env: $1" >&2
  echo "aws-env: log in on the host with: aws sso login --profile $profile" >&2
  [ -n "${AWS_ENV_QUIET:-}" ] || REQUIRE_NETWORK_TARGET=${AWS_SSO_PROBE_TARGET:-sts.amazonaws.com} "$here/require-network.sh" || true
  exit 1
}

command -v aws >/dev/null || { echo "aws-env: the aws CLI (v2) is not on the host PATH; it is needed for SSO login" >&2; exit 1; }

raw=$(timeout 10 aws configure export-credentials --profile "$profile" --format env 2>/dev/null) || fail "no valid SSO credentials for profile '$profile'"

value='[A-Za-z0-9/+=:._-]+'
out=$(printf '%s\n' "$raw" | grep -E "^export (AWS_ACCESS_KEY_ID|AWS_SECRET_ACCESS_KEY|AWS_SESSION_TOKEN|AWS_CREDENTIAL_EXPIRATION)=$value\$" || true)
for v in AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN AWS_CREDENTIAL_EXPIRATION; do
  grep -q "^export $v=" <<<"$out" || fail "refusing credentials without $v (only short-lived SSO credentials are allowed)"
done

region=$(timeout 10 aws configure get region --profile "$profile" 2>/dev/null || true)
[[ "$region" =~ ^[a-z0-9-]+$ ]] && out+=$'\n'"export AWS_REGION=$region"
printf '%s\n' "$out"
