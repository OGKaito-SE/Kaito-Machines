#!/usr/bin/env bash
set -euo pipefail

log() { printf '[%s UTC] [linux-desktop] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

CONTAINER_NAME="${KAITO_LINUX_CONTAINER:-kaito-linux-desktop}"
if ! command -v tailscale >/dev/null 2>&1; then
  log 'ERROR: Tailscale CLI is unavailable.'
  exit 1
fi
TAILSCALE_IP="$(tailscale ip -4 | head -n1)"
case "$TAILSCALE_IP" in
  100.*) ;;
  *) log 'ERROR: no Tailscale IPv4 address is available.'; exit 1 ;;
esac
if ! ip link show tailscale0 >/dev/null 2>&1; then
  log 'ERROR: the tailscale0 interface is unavailable.'
  exit 1
fi
if ! sudo docker inspect -f '{{.State.Running}}' "$CONTAINER_NAME" 2>/dev/null | grep -qx true; then
  log 'ERROR: the Linux desktop container is not running.'
  exit 1
fi

# Rebuild host INPUT rules in deterministic order before xrdp starts.
for firewall in iptables ip6tables; do
  if ! command -v "$firewall" >/dev/null 2>&1; then
    log "ERROR: required firewall command '$firewall' is unavailable."
    exit 1
  fi
  while sudo "$firewall" -C INPUT -i lo -p tcp --dport 3389 -j ACCEPT 2>/dev/null; do
    sudo "$firewall" -D INPUT -i lo -p tcp --dport 3389 -j ACCEPT
  done
  while sudo "$firewall" -C INPUT ! -i tailscale0 -p tcp --dport 3389 -j DROP 2>/dev/null; do
    sudo "$firewall" -D INPUT ! -i tailscale0 -p tcp --dport 3389 -j DROP
  done
  sudo "$firewall" -I INPUT 1 ! -i tailscale0 -p tcp --dport 3389 -j DROP
  sudo "$firewall" -I INPUT 1 -i lo -p tcp --dport 3389 -j ACCEPT
done

# Host networking makes the container use the runner's network namespace, so
# these host INPUT rules also filter RDP. Keepalive checks both foreground daemons.
sudo docker exec -d "$CONTAINER_NAME" /bin/sh -c \
  'exec /usr/sbin/xrdp-sesman --nodaemon >>/var/log/kaito-xrdp-sesman.log 2>&1'
sleep 2
sudo docker exec -d "$CONTAINER_NAME" /bin/sh -c \
  'exec /usr/sbin/xrdp --nodaemon >>/var/log/kaito-xrdp.log 2>&1'

rdp_handshake_ok() {
  python3 -c '
import socket, sys
try:
    s = socket.create_connection(("127.0.0.1", 3389), timeout=3)
    s.sendall(bytes.fromhex("030000130ee000000000000100080003000000"))
    data = s.recv(64)
    s.close()
    sys.exit(0 if len(data) >= 6 and data[0] == 3 and data[1] == 0 and data[5] in (0xD0, 0xCF) else 1)
except Exception:
    sys.exit(1)
'
}

for _ in $(seq 1 30); do
  if rdp_handshake_ok; then
    log "XFCE/xrdp is ready on $TAILSCALE_IP:3389; non-Tailscale RDP traffic is blocked."
    exit 0
  fi
  sleep 2
done
log 'ERROR: xrdp did not complete its readiness handshake.'
sudo docker exec "$CONTAINER_NAME" /bin/sh -c 'tail -n 80 /var/log/kaito-xrdp-sesman.log /var/log/kaito-xrdp.log' 2>/dev/null || true
exit 1
