#!/usr/bin/env bash
set -euo pipefail

linux_distro_map() {
  case "${1:-}" in
    'Ubuntu 22.04 (XFCE)') printf '%s\n' 'ubuntu:22.04|ubuntu' ;;
    'Ubuntu 24.04 (XFCE)') printf '%s\n' 'ubuntu:24.04|ubuntu' ;;
    'Ubuntu 26.04 (XFCE)') printf '%s\n' 'ubuntu:26.04|ubuntu' ;;
    'Debian 13 (XFCE)') printf '%s\n' 'debian:13|debian' ;;
    'Kali Linux (XFCE)') printf '%s\n' 'kalilinux/kali-rolling:latest|kali' ;;
    'Fedora (XFCE)') printf '%s\n' 'fedora:45|fedora' ;;
    *)
      printf 'Unsupported Linux distribution: %s\n' "${1:-<empty>}" >&2
      return 2
      ;;
  esac
}

linux_distro_packages() {
  case "${1:-}" in
    ubuntu) printf '%s\n' 'xfce4 xfce4-session xrdp xorgxrdp xserver-xorg-core dbus-x11 xauth passwd procps' ;;
    debian) printf '%s\n' 'xfce4 xfce4-session xrdp xorgxrdp dbus-x11 xauth passwd procps' ;;
    kali) printf '%s\n' 'kali-desktop-xfce xorg xrdp xorgxrdp dbus-x11 xauth passwd procps' ;;
    fedora) printf '%s\n' 'xrdp xorgxrdp xorg-x11-server-Xorg dbus-x11 xfce4-session xfce4-panel xfwm4 xfdesktop shadow-utils procps-ng' ;;
    *)
      printf 'Unsupported Linux package family: %s\n' "${1:-<empty>}" >&2
      return 2
      ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  if [[ $# -ne 1 ]]; then
    printf 'Usage: %s <distribution label>\n' "$0" >&2
    exit 2
  fi
  linux_distro_map "$1"
fi
