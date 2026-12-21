#!/usr/bin/env bash
set -euo pipefail

log() { printf '[%s UTC] [keepalive-linux] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

LINUX_DISTRO="${LINUX_DISTRO:-Ubuntu 24.04 (XFCE)}"
CONTAINER_NAME="${KAITO_LINUX_CONTAINER:-kaito-linux-desktop}"
DURATION="${DURATION_MINUTES:-330}"
case "$DURATION" in
  ''|*[!0-9]*) log 'ERROR: DURATION_MINUTES must be an integer from 5 to 330.'; exit 2 ;;
esac
DURATION_VALUE=$((10#$DURATION))
if (( DURATION_VALUE < 5 || DURATION_VALUE > 330 )); then
  log 'ERROR: DURATION_MINUTES must be from 5 to 330.'
  exit 2
fi

START="${KAITO_LINUX_STARTED_AT:-$(date +%s)}"
case "$START" in ''|*[!0-9]*) START="$(date +%s)" ;; esac
END=$((START + DURATION_VALUE * 60))
NOW="$(date +%s)"
if (( NOW >= END )); then
  log 'Session duration expired during setup; ending the workflow.'
  exit 0
fi

log "$LINUX_DISTRO XFCE session active for up to $DURATION_VALUE minutes from job start."
TICK=0
while (( $(date +%s) < END )); do
  sleep 60
  TICK=$((TICK + 1))
  if (( TICK % 5 == 0 )); then
    REMAINING=$(( (END - $(date +%s)) / 60 ))
    CONTAINER_UP="$(sudo docker inspect -f '{{.State.Running}}' "$CONTAINER_NAME" 2>/dev/null || true)"
    if [[ "$CONTAINER_UP" == true ]] \
      && sudo docker exec "$CONTAINER_NAME" pgrep -x xrdp >/dev/null 2>&1 \
      && sudo docker exec "$CONTAINER_NAME" pgrep -x xrdp-sesman >/dev/null 2>&1 \
      && tailscale ip -4 >/dev/null 2>&1; then
      STATUS='container, xrdp, sesman, and Tailscale active'
    else
      STATUS='warning: container, xrdp, sesman, or Tailscale is not active'
    fi
    log "heartbeat #$TICK | about $REMAINING minutes remaining | $STATUS"
  fi
done

log 'Session duration reached; ending the desktop session.'
