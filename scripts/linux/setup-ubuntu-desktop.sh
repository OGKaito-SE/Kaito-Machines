#!/usr/bin/env bash
set -euo pipefail

log() { printf '[%s UTC] [ubuntu-desktop] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

DESKTOP_USER="${DESKTOP_USER:-runner}"
PASSWORD="${LINUX_PASSWORD:-}"
TAILSCALE_KEY="${TAILSCALE_AUTH_KEY:-}"

if [ -z "$PASSWORD" ]; then
  log "ERROR: required repository secret LINUX_PASSWORD is missing."
  exit 1
fi
if [ -z "$TAILSCALE_KEY" ]; then
  log "ERROR: required repository secret TAILSCALE_AUTH_KEY is missing."
  exit 1
fi
if [ "${#PASSWORD}" -lt 12 ]; then
  log "ERROR: LINUX_PASSWORD must be at least 12 characters."
  exit 1
fi
case "$PASSWORD" in
  *:*|*$'\n'*|*$'\r'*)
    log "ERROR: LINUX_PASSWORD must not contain a colon or newline."
    exit 1
    ;;
esac
if ! id -u "$DESKTOP_USER" >/dev/null 2>&1; then
  log "ERROR: expected runner account '$DESKTOP_USER' was not found."
  exit 1
fi

log "Installing firewall tooling before the desktop packages..."
sudo apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq iptables
for firewall in iptables ip6tables; do
  if ! command -v "$firewall" >/dev/null 2>&1; then
    log "ERROR: required firewall command '$firewall' is unavailable."
    exit 1
  fi
  if ! sudo "$firewall" -C INPUT ! -i tailscale0 -p tcp --dport 3389 -j DROP 2>/dev/null; then
    sudo "$firewall" -I INPUT 1 ! -i tailscale0 -p tcp --dport 3389 -j DROP
  fi
done

log "Installing XFCE, xrdp, and session support..."
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq xfce4 xrdp dbus-x11

sudo usermod -aG ssl-cert xrdp
printf '%s:%s\n' "$DESKTOP_USER" "$PASSWORD" | sudo chpasswd
unset PASSWORD LINUX_PASSWORD TAILSCALE_KEY TAILSCALE_AUTH_KEY

USER_HOME="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
if [ -z "$USER_HOME" ] || [ ! -d "$USER_HOME" ]; then
  log "ERROR: home directory for '$DESKTOP_USER' was not found."
  exit 1
fi
printf '%s\n' 'unset DBUS_SESSION_BUS_ADDRESS' 'unset XDG_RUNTIME_DIR' 'exec startxfce4' \
  | sudo tee "$USER_HOME/.xsession" >/dev/null
sudo chown "$DESKTOP_USER:$DESKTOP_USER" "$USER_HOME/.xsession"
sudo chmod 700 "$USER_HOME/.xsession"

# Keep the service stopped until Tailscale is connected and the port filter is installed.
sudo systemctl stop xrdp 2>/dev/null || true
sudo systemctl stop xrdp-sesman 2>/dev/null || true
log "XFCE and xrdp are installed; the RDP password is configured without printing it."
