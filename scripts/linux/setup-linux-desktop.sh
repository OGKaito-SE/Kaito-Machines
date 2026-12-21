#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/linux/linux-distro-map.sh
source "$SCRIPT_DIR/linux-distro-map.sh"

log() { printf '[%s UTC] [linux-desktop] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

LINUX_DISTRO="${LINUX_DISTRO:-Ubuntu 24.04 (XFCE)}"
DESKTOP_USER="${DESKTOP_USER:-runner}"
CONTAINER_NAME="${KAITO_LINUX_CONTAINER:-kaito-linux-desktop}"
PASSWORD="${LINUX_PASSWORD:-}"
bash "$SCRIPT_DIR/preflight-linux-desktop.sh"

MAPPING="$(linux_distro_map "$LINUX_DISTRO")"
IMAGE="${MAPPING%%|*}"
PACKAGE_FAMILY="${MAPPING#*|}"
PACKAGE_LIST="$(linux_distro_packages "$PACKAGE_FAMILY")"

if ! command -v docker >/dev/null 2>&1; then
  log 'ERROR: Docker CLI is unavailable on this runner.'
  exit 1
fi
if ! sudo docker info >/dev/null 2>&1; then
  log 'ERROR: Docker Engine is unavailable or not running.'
  exit 1
fi
if [[ ! "$CONTAINER_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
  log 'ERROR: KAITO_LINUX_CONTAINER contains unsupported characters.'
  exit 1
fi

log 'Installing host firewall tooling before the desktop container starts...'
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

log "Pulling $IMAGE for $LINUX_DISTRO..."
sudo docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
sudo docker pull "$IMAGE"
sudo docker run --detach --name "$CONTAINER_NAME" --network host --init \
  --entrypoint /bin/sh "$IMAGE" -c 'while :; do sleep 3600; done' >/dev/null

log "Installing XFCE and xrdp packages inside the $PACKAGE_FAMILY container..."
sudo docker exec -i -e "LINUX_PACKAGE_FAMILY=$PACKAGE_FAMILY" -e "LINUX_DESKTOP_PACKAGES=$PACKAGE_LIST" \
  -e "DESKTOP_USER=$DESKTOP_USER" "$CONTAINER_NAME" /bin/sh -eu -s <<'CONTAINER_SETUP'
FAMILY="${LINUX_PACKAGE_FAMILY:?}"
DESKTOP_PACKAGES="${LINUX_DESKTOP_PACKAGES:?}"
DESKTOP_USER="${DESKTOP_USER:?}"

if [ "$FAMILY" != fedora ]; then
  cat >/usr/sbin/policy-rc.d <<'POLICY_RC_D'
#!/bin/sh
exit 101
POLICY_RC_D
  chmod 755 /usr/sbin/policy-rc.d
  trap 'rm -f /usr/sbin/policy-rc.d' EXIT

  if [ "$FAMILY" = ubuntu ]; then
    if [ -f /etc/apt/sources.list.d/ubuntu.sources ]; then
      sed -i -E '/^Components:/ { /(^|[[:space:]])universe([[:space:]]|$)/! s/[[:space:]]*$/ universe/; }' /etc/apt/sources.list.d/ubuntu.sources
    fi
    if [ -f /etc/apt/sources.list ]; then
      sed -i -E '/^[[:space:]]*deb[[:space:]]/ { /[[:space:]]universe([[:space:]]|$)/! s/[[:space:]]*$/ universe/; }' /etc/apt/sources.list
    fi
  fi

  export DEBIAN_FRONTEND=noninteractive
  apt-get update
  printf '%s\n' "$DESKTOP_PACKAGES" | xargs apt-get install -y
else
  printf '%s\n' "$DESKTOP_PACKAGES" | xargs dnf -y install
fi

if ! id -u "$DESKTOP_USER" >/dev/null 2>&1; then
  useradd --create-home --shell /bin/bash "$DESKTOP_USER"
fi
USER_HOME="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
if [ -z "$USER_HOME" ] || [ ! -d "$USER_HOME" ]; then
  echo "Unable to locate the home directory for $DESKTOP_USER." >&2
  exit 1
fi

if getent group ssl-cert >/dev/null 2>&1 && id -u xrdp >/dev/null 2>&1; then
  usermod -aG ssl-cert xrdp
fi
mkdir -p /run/xrdp /var/log
if id -u xrdp >/dev/null 2>&1; then
  chown xrdp:xrdp /run/xrdp
fi

command -v xrdp >/dev/null
command -v xrdp-sesman >/dev/null
command -v dbus-launch >/dev/null
command -v startxfce4 >/dev/null

cat >/etc/xrdp/startwm.sh <<'XRDP_STARTWM'
#!/bin/sh
unset DBUS_SESSION_BUS_ADDRESS
unset XDG_RUNTIME_DIR
exec dbus-launch --exit-with-session startxfce4
XRDP_STARTWM
chmod 755 /etc/xrdp/startwm.sh

cat >"$USER_HOME/.xsession" <<'XSESSION'
#!/bin/sh
unset DBUS_SESSION_BUS_ADDRESS
unset XDG_RUNTIME_DIR
exec dbus-launch --exit-with-session startxfce4
XSESSION
chown "$DESKTOP_USER:$DESKTOP_USER" "$USER_HOME/.xsession"
chmod 700 "$USER_HOME/.xsession"

if command -v pkill >/dev/null 2>&1; then
  pkill -x xrdp-sesman 2>/dev/null || true
  pkill -x xrdp 2>/dev/null || true
fi
rm -f /usr/sbin/policy-rc.d
CONTAINER_SETUP

printf '%s:%s\n' "$DESKTOP_USER" "$PASSWORD" | sudo docker exec -i "$CONTAINER_NAME" chpasswd
unset PASSWORD LINUX_PASSWORD
log "$LINUX_DISTRO packages and the temporary desktop login are ready; xrdp remains stopped until Tailscale is connected."
