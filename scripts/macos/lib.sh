# shellcheck shell=bash

KAITO_LANG="${KAITO_LANG:-en}"
[ "$KAITO_LANG" = id ] || KAITO_LANG=en

msg() { if [ "$KAITO_LANG" = id ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }

kaito_info() { printf '[kaito] %s\n' "$(msg "$1" "$2")"; }
kaito_warn() {
  if [ -n "${GITHUB_ACTIONS:-}" ]; then printf '::warning::[kaito] %s\n' "$(msg "$1" "$2")"
  else printf '[kaito] ! %s\n' "$(msg "$1" "$2")"; fi
}
kaito_die() {
  if [ -n "${GITHUB_ACTIONS:-}" ]; then printf '::error::[kaito] %s\n' "$(msg "$1" "$2")"
  else printf '[kaito] x %s\n' "$(msg "$1" "$2")" >&2; fi
  exit 1
}

kaito_lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

kaito_secret() {
  local name=$1 var="${1}_VAR"
  if [ -n "${!name:-}" ]; then
    printf '%s' "${!name}"
  elif [ -n "${!var:-}" ]; then
    kaito_warn \
      "$name was read from a repository VARIABLE (not masked). Move it to Secrets." \
      "$name dibaca dari VARIABLE repository (tidak disamarkan). Pindahkan ke Secrets." >&2
    printf '::add-mask::%s\n' "${!var}" >&2
    printf '%s' "${!var}"
  fi
}

kaito_summary() { if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then printf '%s\n' "$1" >>"$GITHUB_STEP_SUMMARY"; fi; return 0; }
kaito_output() { if [ -n "${GITHUB_OUTPUT:-}" ]; then printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"; fi; return 0; }
kaito_mask() { if [ -n "${GITHUB_ACTIONS:-}" ]; then printf '::add-mask::%s\n' "$1"; fi; return 0; }

kaito_port_open() { (exec 3<>"/dev/tcp/127.0.0.1/$1") >/dev/null 2>&1; }

kaito_wait_port() {
  local port=$1 secs=$2 i=0
  while [ "$i" -lt "$secs" ]; do
    kaito_port_open "$port" && return 0
    sleep 1
    i=$((i + 1))
  done
  return 1
}

kaito_free_bytes() { df -k / | awk 'NR == 2 { printf "%.0f", $4 * 1024 }'; }

kaito_human() {
  awk -v b="${1:-0}" 'BEGIN {
    split("B KB MB GB TB", u, " "); i = 1
    while (b >= 1024 && i < 5) { b /= 1024; i++ }
    if (i == 1) printf "%d %s", b, u[i]; else printf "%.1f %s", b, u[i]
  }'
}

kaito_bounded() {
  local secs=$1 pid killer rc
  shift
  "$@" &
  pid=$!
  ( sleep "$secs"; kill "$pid" 2>/dev/null ) &
  killer=$!
  wait "$pid" 2>/dev/null
  rc=$?
  kill "$killer" 2>/dev/null
  wait "$killer" 2>/dev/null
  return "$rc"
}

kaito_brew() {
  if [ "$(id -u)" -eq 0 ] && [ -n "${SUDO_USER:-}" ]; then
    sudo -u "$SUDO_USER" -H env HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 NONINTERACTIVE=1 brew "$@"
  else
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 NONINTERACTIVE=1 brew "$@"
  fi
}
