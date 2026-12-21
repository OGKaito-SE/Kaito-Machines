#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/linux/linux-distro-map.sh
source "$SCRIPT_DIR/linux-distro-map.sh"

log() { printf '[%s UTC] [linux-preflight] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

LINUX_DISTRO="${LINUX_DISTRO:-Ubuntu 24.04 (XFCE)}"
DESKTOP_USER="${DESKTOP_USER:-runner}"
PASSWORD="${LINUX_PASSWORD:-}"
TAILSCALE_KEY="${TAILSCALE_AUTH_KEY:-}"
DURATION="${DURATION_MINUTES:-330}"

if ! linux_distro_map "$LINUX_DISTRO" >/dev/null; then
  log 'ERROR: choose one of the supported Linux distributions.'
  exit 2
fi
if [[ -z "$PASSWORD" ]]; then
  log 'ERROR: required repository secret LINUX_PASSWORD is missing.'
  exit 2
fi
if [[ "${#PASSWORD}" -lt 12 ]]; then
  log 'ERROR: LINUX_PASSWORD must be at least 12 characters.'
  exit 2
fi
case "$PASSWORD" in
  *:*|*$'\n'*|*$'\r'*)
    log 'ERROR: LINUX_PASSWORD must not contain a colon or newline.'
    exit 2
    ;;
esac
if [[ -z "$TAILSCALE_KEY" ]]; then
  log 'ERROR: required repository secret TAILSCALE_AUTH_KEY is missing.'
  exit 2
fi
if [[ ! "$DESKTOP_USER" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
  log 'ERROR: DESKTOP_USER contains unsupported characters.'
  exit 2
fi
case "$DURATION" in
  ''|*[!0-9]*)
    log 'ERROR: DURATION_MINUTES must be an integer from 5 to 330.'
    exit 2
    ;;
esac
DURATION_VALUE=$((10#$DURATION))
if (( DURATION_VALUE < 5 || DURATION_VALUE > 330 )); then
  log 'ERROR: DURATION_MINUTES must be from 5 to 330.'
  exit 2
fi

log "Preflight passed for $LINUX_DISTRO; session limit is $DURATION minutes."
