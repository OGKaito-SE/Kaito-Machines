#!/usr/bin/env bash
set -u

DESKTOP_USER="${DESKTOP_USER:-runner}"
sudo systemctl stop xrdp 2>/dev/null || true
sudo systemctl stop xrdp-sesman 2>/dev/null || true
if id -u "$DESKTOP_USER" >/dev/null 2>&1; then
  sudo passwd --lock "$DESKTOP_USER" >/dev/null 2>&1 || true
fi
printf '[%s UTC] [ubuntu-desktop] Desktop services stopped and temporary password login locked.\n' "$(date -u +%H:%M:%S)"
