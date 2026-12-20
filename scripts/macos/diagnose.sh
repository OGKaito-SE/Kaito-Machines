#!/usr/bin/env bash
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

user="${KAITO_USERNAME:-runner}"
desktop="$(kaito_lower "${KAITO_DESKTOP:-true}")"
host="${KAITO_HOST:-}"
rows="$(mktemp -t kaito-diag.XXXXXX)"
add() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$rows"; }

if kaito_port_open 22; then add OK "SSH listener on port 22" "listening"; else add FAIL "SSH listener on port 22" "nothing listening - Remote Login is off"; fi
rl="$(sudo systemsetup -getremotelogin 2>&1 | head -n 1 | sed 's/^Remote Login: //' || true)"
add INFO "Remote Login setting" "${rl:-unknown}"

if [ "$desktop" = true ]; then
  if kaito_port_open 5900; then add OK "Screen Sharing listener on port 5900" "listening"; else add WARN "Screen Sharing listener on port 5900" "not listening - GUI unavailable (SSH still works)"; fi
  if pgrep -x screensharingd >/dev/null 2>&1 || pgrep -x ARDAgent >/dev/null 2>&1; then add OK "Screen Sharing agent" "running"; else add INFO "Screen Sharing agent" "not running yet (starts on the first connection)"; fi
fi

if id -u "$user" >/dev/null 2>&1; then
  add OK "User '$user' exists" "uid $(id -u "$user")"
  if dsmemberutil checkmembership -U "$user" -G admin 2>/dev/null | grep -q 'is a member'; then add OK "User '$user' is an administrator" "member of admin"; else add WARN "User '$user' is an administrator" "not in the admin group"; fi
else
  add FAIL "User '$user' exists" "id could not find the account"
fi

fw="$(/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate 2>/dev/null | head -n 1 || true)"
add INFO "Application firewall" "${fw:-unknown}"
console="$(stat -f%Su /dev/console 2>/dev/null || true)"
add INFO "User logged in at the console" "${console:-none}"

if command -v tailscale >/dev/null 2>&1; then
  ip4="$(tailscale ip -4 2>/dev/null | head -n 1 || true)"
  state="$(tailscale status 2>&1 | head -n 1 | tr -s ' ' | cut -c1-80 || true)"
  if [ -n "$ip4" ]; then add OK "Tailscale" "ip=$ip4"; else add FAIL "Tailscale" "no tailnet address ($state)"; fi
  [ -n "$host" ] || host="$ip4"
fi
if [ -n "$host" ]; then
  if (exec 3<>"/dev/tcp/$host/22") >/dev/null 2>&1; then add OK "TCP $host:22 from this machine" "connects"; else add FAIL "TCP $host:22 from this machine" "refused / blocked"; fi
fi

add INFO "Sessions right now" "$(who 2>/dev/null | awk '{ printf "%s ", $1 }' | cut -c1-120)"

fails="$(grep -c '^FAIL' "$rows" || true)"
echo
awk -F'\t' '{ printf "  [%-4s] %s - %s\n", $1, $2, $3 }' "$rows"
echo
if [ "${fails:-0}" -gt 0 ]; then
  kaito_warn "Self-test: $fails check(s) FAILED - see the job summary." "Self-test: $fails pemeriksaan GAGAL - lihat job summary."
else
  kaito_info "Self-test: server side looks fine." "Self-test: sisi server terlihat baik."
fi

table="$(awk -F'\t' '{ gsub(/\|/, "/", $3); printf "| %s | %s | %s |\n", $1, $2, $3 }' "$rows")"
kaito_summary "

| Result | Check | Detail |
|---|---|---|
${table}

**Cannot connect?** Make sure Tailscale runs on your device and is signed in to the same tailnet as \`${host:-the runner}\`.
**Black screen over VNC?** macOS needs the *Screen Recording* permission for Screen Sharing; use SSH, or enable Screen Sharing in System Settings on a Mac you own."
rm -f "$rows"
exit 0
