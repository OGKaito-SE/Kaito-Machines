#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PREFLIGHT="$SCRIPT_DIR/preflight-linux-desktop.sh"
TMP_OUTPUT="$(mktemp)"
trap 'rm -f "$TMP_OUTPUT"' EXIT

run_case() {
  local expected="$1"
  local description="$2"
  shift 2
  local status=0
  if env -i PATH="$PATH" \
    LINUX_DISTRO='Ubuntu 24.04 (XFCE)' \
    LINUX_PASSWORD='correct-horse-battery-staple' \
    TAILSCALE_AUTH_KEY='tskey-test' \
    DESKTOP_USER='runner' \
    DURATION_MINUTES='5' \
    "$@" bash "$PREFLIGHT" >"$TMP_OUTPUT" 2>&1; then
    status=0
  else
    status=$?
  fi
  if [[ "$expected" == success && "$status" -ne 0 ]]; then
    cat "$TMP_OUTPUT" >&2
    printf 'FAIL: expected success for %s.\n' "$description" >&2
    exit 1
  fi
  if [[ "$expected" == failure && "$status" -eq 0 ]]; then
    printf 'FAIL: expected failure for %s.\n' "$description" >&2
    exit 1
  fi
  if grep -q 'correct-horse-battery-staple\|tskey-test' "$TMP_OUTPUT"; then
    printf 'FAIL: preflight leaked a secret for %s.\n' "$description" >&2
    exit 1
  fi
}

run_case success 'valid values'
run_case failure 'missing Linux password' LINUX_PASSWORD=
run_case failure 'short Linux password' LINUX_PASSWORD=short
run_case failure 'colon in Linux password' LINUX_PASSWORD='password:with:colon'
run_case failure 'missing Tailscale key' TAILSCALE_AUTH_KEY=
run_case failure 'unsupported distribution' LINUX_DISTRO='Ubuntu 25.04 (XFCE)'
run_case failure 'invalid desktop username' DESKTOP_USER='runner;id'
run_case failure 'duration below minimum' DURATION_MINUTES=4
run_case failure 'duration above maximum' DURATION_MINUTES=331
run_case failure 'nonnumeric duration' DURATION_MINUTES=abc
run_case success 'zero-padded duration' DURATION_MINUTES=008
run_case success 'maximum duration' DURATION_MINUTES=330

echo 'Linux desktop preflight cases: OK'
