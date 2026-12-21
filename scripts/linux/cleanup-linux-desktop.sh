#!/usr/bin/env bash
set -u

CONTAINER_NAME="${KAITO_LINUX_CONTAINER:-kaito-linux-desktop}"
if command -v docker >/dev/null 2>&1; then
  sudo docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
fi
printf '[%s UTC] [linux-desktop] Temporary desktop container stopped and removed.\n' "$(date -u +%H:%M:%S)"
