#!/usr/bin/env bash
# Kaito-Machine: hold a Dockur Windows session alive on a Linux runner.
# Blocks until DUR minutes elapse, healing the container if it exits.
set -u

log() { printf '[%s UTC] [keepalive] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

# X.224 handshake probe (a bare TCP connect answers via the Docker proxy
# even while Windows is still installing).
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

DUR="${DUR:-360}"
case "$DUR" in ''|*[!0-9]*) DUR=360 ;; esac
[ "$DUR" -lt 10 ] && DUR=10
[ "$DUR" -gt 360 ] && DUR=360

# The job has a hard 360-minute limit and setup already consumed part of
# it. Reserve time at the end for container stop + relay, and a full
# hour when a snapshot capture was requested (pack + encrypt + upload
# the disk) -- previously capture started with seconds left in the job
# and was killed by the timeout before it could save anything.
RESERVE=120
case "${DOCKUR_CAPTURE_SNAPSHOT:-no}" in
  yes|true|1) RESERVE=3600 ;;
esac
case "${JOB_START_EPOCH:-}" in
  ''|*[!0-9]*) JOB_START_EPOCH=0 ;;
esac
if [ "$JOB_START_EPOCH" -gt 0 ]; then
  ELAPSED=$(( $(date +%s) - JOB_START_EPOCH ))
  ALLOWED=$(( (21600 - RESERVE - ELAPSED) / 60 ))
  [ "$ALLOWED" -lt 1 ] && ALLOWED=1
  if [ "$DUR" -gt "$ALLOWED" ]; then
    log "Clamping session length ${DUR} -> ${ALLOWED} minutes (360-min job limit, setup elapsed ${ELAPSED}s, end reserve ${RESERVE}s)."
    DUR="$ALLOWED"
  fi
elif [ "$RESERVE" -gt 120 ] && [ "$DUR" -gt 240 ]; then
  log "WARN: no JOB_START_EPOCH; capping capture session at 240 minutes so the capture fits the job."
  DUR=240
fi

log "SESSION ACTIVE (Dockur) - holding for $DUR minutes."
end=$(( $(date +%s) + DUR * 60 ))
tick=0
while [ "$(date +%s)" -lt "$end" ]; do
  tick=$((tick + 1))

  state="$(docker inspect -f '{{.State.Running}}' kaito-win11 2>/dev/null || echo false)"
  if [ "$state" != "true" ]; then
    log "Container not running; restarting..."
    docker start kaito-win11 >/dev/null 2>&1 || true
  fi

  if [ $((tick % 5)) -eq 0 ]; then
    remain=$(( (end - $(date +%s)) / 60 ))
    if rdp_handshake_ok; then
      rdp="handshake-ok"
    else
      rdp="not-ready"
    fi
    log "beat #$tick | remaining ~${remain} minutes | RDP=$rdp"
  fi

  sleep 60
done

log "Session duration reached; ending keepalive."
exit 0
