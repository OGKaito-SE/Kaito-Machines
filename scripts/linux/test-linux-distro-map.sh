#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/linux/linux-distro-map.sh
source "$SCRIPT_DIR/linux-distro-map.sh"

while IFS='|' read -r label expected_image expected_family; do
  [[ -n "$label" ]] || continue
  actual="$(linux_distro_map "$label")"
  expected="${expected_image}|${expected_family}"
  if [[ "$actual" != "$expected" ]]; then
    printf 'FAIL: %s mapped to %s, expected %s\n' "$label" "$actual" "$expected" >&2
    exit 1
  fi
done <<'EXPECTED'
Ubuntu 22.04 (XFCE)|ubuntu:22.04|ubuntu
Ubuntu 24.04 (XFCE)|ubuntu:24.04|ubuntu
Ubuntu 26.04 (XFCE)|ubuntu:26.04|ubuntu
Debian 13 (XFCE)|debian:13|debian
Kali Linux (XFCE)|kalilinux/kali-rolling:latest|kali
Fedora (XFCE)|fedora:45|fedora
EXPECTED

if linux_distro_map 'Ubuntu 25.04 (XFCE)' >/dev/null 2>&1; then
  echo 'FAIL: unsupported distribution was accepted.' >&2
  exit 1
fi

for family in ubuntu debian kali fedora; do
  case "$family" in
    ubuntu) expected='xfce4 xfce4-session xrdp xorgxrdp xserver-xorg-core dbus-x11 xauth passwd procps' ;;
    debian) expected='xfce4 xfce4-session xrdp xorgxrdp dbus-x11 xauth passwd procps' ;;
    kali) expected='kali-desktop-xfce xorg xrdp xorgxrdp dbus-x11 xauth passwd procps' ;;
    fedora) expected='xrdp xorgxrdp xorg-x11-server-Xorg dbus-x11 xfce4-session xfce4-panel xfwm4 xfdesktop shadow-utils procps-ng' ;;
  esac
  actual="$(linux_distro_packages "$family")"
  if [[ "$actual" != "$expected" ]]; then
    printf 'FAIL: %s package set was %s, expected %s\n' "$family" "$actual" "$expected" >&2
    exit 1
  fi
done

if linux_distro_packages unknown >/dev/null 2>&1; then
  echo 'FAIL: unsupported package family was accepted.' >&2
  exit 1
fi

echo 'Linux distribution mappings: OK'
