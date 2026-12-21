#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SETUP="$SCRIPT_DIR/setup-linux-desktop.sh"
START="$SCRIPT_DIR/start-linux-desktop.sh"

line_of() {
  local needle="$1"
  local file="$2"
  grep -nF -- "$needle" "$file" | head -n1 | cut -d: -f1
}

setup_drop="$(line_of 'sudo "$firewall" -I INPUT 1 ! -i tailscale0' "$SETUP")"
container_start="$(line_of 'sudo docker run --detach' "$SETUP")"
if [[ -z "$setup_drop" || -z "$container_start" || "$setup_drop" -ge "$container_start" ]]; then
  echo 'FAIL: setup must install the non-Tailscale RDP drop before starting the container.' >&2
  exit 1
fi

start_drop="$(line_of 'sudo "$firewall" -I INPUT 1 ! -i tailscale0' "$START")"
start_loopback="$(line_of 'sudo "$firewall" -I INPUT 1 -i lo' "$START")"
sesman_start="$(line_of 'xrdp-sesman --nodaemon' "$START")"
xrdp_start="$(line_of 'xrdp --nodaemon' "$START")"
if [[ -z "$start_drop" || -z "$start_loopback" || -z "$sesman_start" || -z "$xrdp_start" ]] \
  || (( start_drop >= sesman_start || start_drop >= xrdp_start \
    || start_loopback >= sesman_start || start_loopback >= xrdp_start )); then
  echo 'FAIL: firewall rules must precede both xrdp daemon starts.' >&2
  exit 1
fi

echo 'Linux RDP firewall ordering: OK'
