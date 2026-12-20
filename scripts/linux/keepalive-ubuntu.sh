#!/usr/bin/env bash
set -euo pipefail

log() { printf '[%s UTC] [keepalive-ubuntu] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

DURATION="${DURATION_MINUTES:-330}"
case "$DURATION" in
  ''|*[!0-9]*) log "ERROR: DURATION_MINUTES must be an integer from 5 to 330."; exit 2 ;;
esac
if [ "$DURATION" -lt 5 ] || [ "$DURATION" -gt 330 ]; then
  log "ERROR: DURATION_MINUTES must be from 5 to 330."
  exit 2
fi

START="${KAITO_LINUX_STARTED_AT:-$(date +%s)}"
case "$START" in ''|*[!0-9]*) START="$(date +%s)" ;; esac
END=$((START + DURATION * 60))
NOW="$(date +%s)"
if [ "$NOW" -ge "$END" ]; then
  log "Session duration expired during setup; ending the workflow."
  exit 0
fi

log "Ubuntu desktop session active for up to $DURATION minutes from job start."
TICK=0
while [ "$(date +%s)" -lt "$END" ]; do
  sleep 60
  TICK=$((TICK + 1))
  if [ $((TICK % 5)) -eq 0 ]; then
    REMAINING=$(( (END - $(date +%s)) / 60 ))
    if systemctl is-active --quiet xrdp && tailscale ip -4 >/dev/null 2>&1; then
      STATUS="xrdp active; Tailscale connected"
    else
      STATUS="warning: xrdp or Tailscale is not active"
    fi
    log "heartbeat #$TICK | about $REMAINING minutes remaining | $STATUS"
  fi
done

log "Session duration reached; ending the desktop session."
