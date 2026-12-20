#!/usr/bin/env bash
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

clamp() {
  local v=$1
  case "$v" in '' | *[!0-9]*) v=$2 ;; esac
  [ "$v" -lt "$3" ] && v=$3
  [ "$v" -gt "$4" ] && v=$4
  printf '%s' "$v"
}

duration_min="$(clamp "${KAITO_DURATION:-330}" 330 5 345)"
idle_min="$(clamp "${KAITO_IDLE:-30}" 30 0 345)"
tick="${KAITO_TICK:-20}"
stop_file=/tmp/kaito/STOP
mkdir -p /tmp/kaito
rm -f "$stop_file"

now="$(date +%s)"
deadline=$((now + duration_min * 60))
case "${KAITO_STARTED_AT:-}" in
  '' | *[!0-9]*) ;;
  *)
    deadline=$((KAITO_STARTED_AT + duration_min * 60))
    floor=$((now + 600))
    [ "$deadline" -lt "$floor" ] && deadline=$floor
    cap=$((KAITO_STARTED_AT + 350 * 60))
    [ "$deadline" -gt "$cap" ] && deadline=$cap
    ;;
esac
[ -n "${KAITO_DURATION_SECONDS:-}" ] && deadline=$((now + KAITO_DURATION_SECONDS))

caff=''
if command -v caffeinate >/dev/null 2>&1; then
  caffeinate -dimsu &
  caff=$!
fi
trap '[ -n "$caff" ] && kill "$caff" 2>/dev/null' EXIT

remaining=$(((deadline - now) / 60))
[ "$remaining" -lt 0 ] && remaining=0
kaito_info "Session running for about ${remaining} more min (idle stop: ${idle_min} min)" \
        "Sesi berjalan sekitar ${remaining} menit lagi (stop saat idle: ${idle_min} menit)"

last_active="$now"
last_log=$((now - 600))
while true; do
  now="$(date +%s)"
  active="$(netstat -an -p tcp 2>/dev/null | awk '$6 == "ESTABLISHED" && ($4 ~ /\.22$/ || $4 ~ /\.5900$/)' | wc -l | tr -d ' ')"
  case "$active" in '' | *[!0-9]*) active=0 ;; esac
  [ "$active" -gt 0 ] && last_active=$now

  if [ -e "$stop_file" ]; then kaito_info "Stop file found - ending session" "File STOP ditemukan - mengakhiri sesi"; break; fi
  if [ "$now" -ge "$deadline" ]; then kaito_info "Time limit reached - ending session" "Batas waktu tercapai - mengakhiri sesi"; break; fi
  if [ "$idle_min" -gt 0 ] && [ $((now - last_active)) -ge $((idle_min * 60)) ]; then
    kaito_info "No SSH/VNC session for ${idle_min} min - ending session" "Tidak ada sesi SSH/VNC selama ${idle_min} menit - mengakhiri sesi"
    break
  fi
  if [ $((now - last_log)) -ge 300 ]; then
    left=$(((deadline - now) / 60))
    kaito_info "Alive - ${left} min left, active connections: ${active}" "Aktif - sisa ${left} menit, koneksi aktif: ${active}"
    last_log=$now
  fi
  sleep "$tick"
done
exit 0
