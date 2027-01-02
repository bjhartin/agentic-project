#!/usr/bin/env bash
set -euo pipefail
aws configure export-credentials --profile "${AWS_SSO_PROFILE:-agentic}" --format env 2>/dev/null
