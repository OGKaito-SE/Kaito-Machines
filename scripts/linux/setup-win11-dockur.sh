#!/usr/bin/env bash
# Zankyo-VM: Windows 11 (Dockur) on a Linux GitHub runner.
# Runs dockurr/windows (QEMU/KVM) detached, then waits until the guest
# RDP port answers on the host. Credentials come from env/secrets only.
set -euo pipefail

log() { printf '[%s UTC] [win11-dockur] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

# Real RDP readiness: a bare TCP connect succeeds instantly against the
# Docker port proxy long before the guest RDP stack exists. Require an
# X.224 Connection Confirm (same handshake as lib-common.ps1).
rdp_handshake_ok() {
  python3 -c '
import socket, sys
try:
    s = socket.create_connection(("127.0.0.1", 3389), timeout=3)
    s.sendall(bytes.fromhex("030000130ee000000000000100080003000000"))
    d = s.recv(64)
    s.close()
    sys.exit(0 if len(d) >= 6 and d[0] == 3 and d[1] == 0 and d[5] in (0xD0, 0xCF) else 1)
except Exception:
    sys.exit(1)
' 2>/dev/null
}

VERSION="${WIN11_VERSION:-11}"
RAM_SIZE="${DOCKUR_RAM:-8G}"
CPU_CORES="${DOCKUR_CORES:-4}"
DISK_SIZE="${DOCKUR_DISK:-64G}"
USERNAME="${RDP_USER:-zankyo}"
USERNAME="$(printf '%s' "$USERNAME" | tr -cd 'A-Za-z0-9._-' | cut -c1-20)"
[ -n "$USERNAME" ] || USERNAME="zankyo"
PASSWORD="${RDP_PASSWORD:-}"
WAIT_MINUTES="${DOCKUR_WAIT_MINUTES:-180}"

# Pinned by digest so an upstream breaking change cannot silently alter
# sessions. Bump deliberately (update digest after testing a new build).
DOCKUR_IMAGE="dockurr/windows@sha256:16fd7c39a3e48bb946d29c59dc6015942e5b900a1fa5d7e5552053bfc48ee2ea"

if [ "${#PASSWORD}" -lt 8 ]; then
  log "ERROR: RDP_PASSWORD secret is missing or shorter than 8 characters."
  exit 1
fi

# Optional legitimate product key (secret WINDOWS_PRODUCT_KEY); the value
# is never printed. Without it Dockur installs with Microsoft's generic
# setup key only, which does not activate Windows (Settings later shows
# "Not active" / 0xC004F213). A real key matching the selected edition
# (VERSION 11 = Windows 11 Pro; 2022/2025 = Windows Server eval) passed via
# the Dockur KEY variable activates during a fresh install.
# Evaluation editions need no key at all: VERSION 11e is the official
# Windows 11 Enterprise Evaluation ISO (90 days); 2022/2025 likewise map
# to Windows Server evaluations in Dockur.
IS_EVAL=""
case "$VERSION" in
  11e|11l|11i|10e|10l|10i|2025|2022|2019|2016) IS_EVAL=1 ;;
esac

PRODUCT_KEY=""
if [ -n "$IS_EVAL" ]; then
  log "Evaluation edition selected (VERSION=$VERSION); no product key required or applied."
elif [ -n "${WINDOWS_PRODUCT_KEY:-}" ]; then
  KEY_RAW="$(printf '%s' "$WINDOWS_PRODUCT_KEY" | tr -cd 'A-Za-z0-9')"
  if [ "${#KEY_RAW}" -eq 25 ]; then
    PRODUCT_KEY="$(printf '%s' "$KEY_RAW" | sed 's/\(.....\)\(.....\)\(.....\)\(.....\)\(.....\)/\1-\2-\3-\4-\5/')"
    log "WINDOWS_PRODUCT_KEY secret present (value not printed); fresh install will attempt activation."
  else
    log "WARN: WINDOWS_PRODUCT_KEY secret set but malformed (expected 25 alphanumeric characters); ignoring it, Windows will be not-activated."
  fi
fi

# Keep the guest username out of reserved Windows account names.
case "$(printf '%s' "$USERNAME" | tr '[:upper:]' '[:lower:]')" in
  administrator|guest|docker) USERNAME="zankyo" ;;
esac

command -v docker >/dev/null 2>&1 || { log "ERROR: docker not found on this runner."; exit 1; }
command -v python3 >/dev/null 2>&1 || { sudo apt-get update -qq && sudo apt-get install -y -qq python3; }
docker info >/dev/null 2>&1 || { log "ERROR: docker daemon is not reachable."; exit 1; }

DEVICE_ARGS=()
if [ -e /dev/kvm ]; then
  DEVICE_ARGS+=(--device=/dev/kvm)
  log "KVM device present: /dev/kvm"
else
  log "WARN: /dev/kvm not found; falling back to privileged mode (may be slower)."
  DEVICE_ARGS+=(--privileged)
fi
if [ -e /dev/net/tun ]; then
  DEVICE_ARGS+=(--device=/dev/net/tun)
fi

mkdir -p "$GITHUB_WORKSPACE/win11-storage" "$GITHUB_WORKSPACE/win11-shared"

# A restored snapshot (restore-snapshot.sh) already contains an installed
# disk: boot it directly and skip the ISO download + Windows Setup.
EXISTING_DISK=""
if compgen -G "$GITHUB_WORKSPACE/win11-storage/*.img" >/dev/null \
  || compgen -G "$GITHUB_WORKSPACE/win11-storage/*.qcow2" >/dev/null; then
  EXISTING_DISK=1
  log "Existing Windows disk found in win11-storage; booting snapshot (no ISO download/install)."
fi

# Fresh installs only: stage a copy of the repo OEM folder at /oem. Dockur
# copies it to C:\OEM in the guest and runs install.bat at the final Setup
# step (wallpaper, and dev tools when enabled).
# Guest scripts gate themselves on sentinel files the stage adds below:
# wallpaper.enabled (custom_wallpaper != no) and dev-tools.enabled
# (dev_tools=basic). Snapshot boots already carry their baked-in state.
OEM_ARGS=()
OEM_SRC=""
if [ -z "$EXISTING_DISK" ]; then
  OEM_STAGE="$GITHUB_WORKSPACE/.oem-stage"
  rm -rf "$OEM_STAGE"
  mkdir -p "$OEM_STAGE"
  cp -R "$GITHUB_WORKSPACE/oem/." "$OEM_STAGE/"
  if [ "${CUSTOM_WALLPAPER:-yes}" != "no" ]; then
    : >"$OEM_STAGE/wallpaper.enabled"
  fi
  if [ "${DEV_TOOLS:-none}" = "basic" ]; then
    : >"$OEM_STAGE/dev-tools.enabled"
    log "Dev tools enabled for this install (Git/Python/Node.js + VS Code latest via C:\\OEM\\install-dev-tools.ps1)..."
  fi
  OEM_SRC="$OEM_STAGE"
  log "Mounting staged OEM folder (final-setup scripts via C:\\OEM\\install.bat)..."
fi
[ -z "$OEM_SRC" ] || OEM_ARGS+=(-v "$OEM_SRC:/oem:ro")

ENV_FILE="$(mktemp)"
chmod 600 "$ENV_FILE"
trap 'rm -f "$ENV_FILE"' EXIT
{
  [ -n "$EXISTING_DISK" ] || printf 'VERSION=%s\n' "$VERSION"
  printf 'USERNAME=%s\n' "$USERNAME"
  printf 'PASSWORD=%s\n' "$PASSWORD"
  if [ -z "$EXISTING_DISK" ] && [ -n "$PRODUCT_KEY" ]; then
    printf 'KEY=%s\n' "$PRODUCT_KEY"
  fi
  printf 'RAM_SIZE=%s\n' "$RAM_SIZE"
  printf 'CPU_CORES=%s\n' "$CPU_CORES"
  printf 'DISK_SIZE=%s\n' "$DISK_SIZE"
} >"$ENV_FILE"

if [ -n "$EXISTING_DISK" ]; then
  log "Pulling $DOCKUR_IMAGE (snapshot boot; guest credentials are the ones baked into the snapshot)..."
else
  log "Pulling $DOCKUR_IMAGE (first run downloads the image, then Windows $VERSION ISO)..."
fi
docker pull "$DOCKUR_IMAGE"

docker rm -f zankyo-win11 >/dev/null 2>&1 || true
log "Starting Windows $VERSION container (user=$USERNAME ram=$RAM_SIZE cores=$CPU_CORES disk=$DISK_SIZE)..."
# shellcheck disable=SC2068
docker run -d --name zankyo-win11 --restart unless-stopped \
  --env-file "$ENV_FILE" \
  -p 3389:3389/tcp -p 3389:3389/udp -p 8006:8006 \
  --cap-add NET_ADMIN \
  ${DEVICE_ARGS[@]+"${DEVICE_ARGS[@]}"} \
  -v "$GITHUB_WORKSPACE/win11-storage:/storage" \
  -v "$GITHUB_WORKSPACE/win11-shared:/shared" \
  ${OEM_ARGS[@]+"${OEM_ARGS[@]}"} \
  --stop-timeout 120 \
  "$DOCKUR_IMAGE" >/dev/null

log "Waiting up to ${WAIT_MINUTES} minutes for the guest RDP handshake on 127.0.0.1:3389 (first boot includes Windows Setup)..."
deadline=$(( $(date +%s) + WAIT_MINUTES * 60 ))
tick=0
while :; do
  state="$(docker inspect -f '{{.State.Running}}' zankyo-win11 2>/dev/null || echo false)"
  if [ "$state" != "true" ]; then
    log "ERROR: container exited during setup. Last logs:"
    docker logs --tail 120 zankyo-win11 || true
    exit 1
  fi

  if rdp_handshake_ok; then
    log "Windows is ready. RDP listening on host port 3389 (user: $USERNAME)."
    if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
      {
        echo "### Windows 11 (Dockur) ready"
        echo "- Version: $VERSION"
        echo "- Username: $USERNAME"
        echo "- Local RDP port: 3389 (publish it with the access step next)"
        if [ -n "$IS_EVAL" ]; then
          echo "- Activation: evaluation edition (no product key required; expires when the evaluation period ends)"
        elif [ -n "$PRODUCT_KEY" ] && [ -z "$EXISTING_DISK" ]; then
          echo "- Activation: WINDOWS_PRODUCT_KEY secret supplied (attempted at install)"
        else
          echo "- Activation: none (generic install key; Windows is not activated)"
        fi
      } >>"$GITHUB_STEP_SUMMARY"
    fi
    exit 0
  fi

  tick=$((tick + 1))
  if [ $((tick % 10)) -eq 0 ]; then
    log "Still installing/booting... last container log lines:"
    docker logs --tail 5 zankyo-win11 2>/dev/null || true
  fi
  if [ "$(date +%s)" -ge "$deadline" ]; then
    log "ERROR: timed out after ${WAIT_MINUTES} minutes waiting for RDP. Last logs:"
    docker logs --tail 200 zankyo-win11 || true
    exit 1
  fi
  sleep 30
done
