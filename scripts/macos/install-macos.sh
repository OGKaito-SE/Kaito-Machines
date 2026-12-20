#!/usr/bin/env bash
# ============================================================
# Kaito macOS — install on a Mac you own (no virtual machine, no GitHub Actions)
# Developer  : @OGKaito-SE
# Repository : https://github.com/OGKaito-SE/Kaito-Machines
# ============================================================
# Turns a real Mac (mini, MacBook, iMac, a rented Mac) into a remote-ready machine:
#   login user + SSH (Remote Login) + Screen Sharing + optional Tailscale + Storage Booster + tuning.
#
#   sudo bash scripts/macos/install-macos.sh --user kaito --tailscale-authkey tskey-auth-xxxx --booster safe
#
# Options:
#   --user NAME               account to create / use                    (default: the user who ran sudo)
#   --tailscale-authkey KEY   join your tailnet (reusable + ephemeral key recommended)
#   --tailscale-hostname N    machine name in the tailnet               (default: kaito-mac)
#   --booster off|safe|deep|max   Storage Booster                       (default: safe)
#   --keep ids                catalog ids max must NOT remove           (default: chrome,xcode)
#   --tune off|light|max      performance tuning                        (default: off)
#   --desktop true|false      enable Screen Sharing                     (default: true)
#   --vnc-legacy true|false   8-character VNC password for third-party viewers (default: false)
#   --language en|id          message language                          (default: en)
# The password is asked interactively (never put it on the command line), or taken from MAC_PASSWORD.
# Written for bash 3.2 (the bash that ships with macOS).
set -Eeuo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

user="${SUDO_USER:-}"
ts_key=''
ts_host='kaito-mac'
booster='safe'
keep='chrome,xcode'
tune='off'
desktop='true'
vnc_legacy='false'

while [ "$#" -gt 0 ]; do
  case "$1" in
    --user) user="${2:?--user needs a value}"; shift 2 ;;
    --tailscale-authkey) ts_key="${2:?}"; shift 2 ;;
    --tailscale-hostname) ts_host="${2:?}"; shift 2 ;;
    --booster) booster="${2:?}"; shift 2 ;;
    --keep) keep="${2:?}"; shift 2 ;;
    --tune) tune="${2:?}"; shift 2 ;;
    --desktop) desktop="${2:?}"; shift 2 ;;
    --vnc-legacy) vnc_legacy="${2:?}"; shift 2 ;;
    --language) KAITO_LANG="${2:?}"; shift 2 ;;
    -h | --help) sed -n '2,30p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) kaito_die "Unknown option: $1 (use --help)" "Opsi tidak dikenal: $1 (pakai --help)" ;;
  esac
done
export KAITO_LANG

[ "$(uname -s)" = Darwin ] || kaito_die "This installer is for macOS." "Installer ini untuk macOS."
[ "$(id -u)" -eq 0 ] || kaito_die "Run it with sudo: sudo bash scripts/macos/install-macos.sh ..." "Jalankan dengan sudo: sudo bash scripts/macos/install-macos.sh ..."
[ -n "$user" ] && [ "$user" != root ] || kaito_die "Give a user with --user NAME." "Berikan user dengan --user NAME."

# ---- password (interactive, never echoed) -------------------------------------
if [ -z "${MAC_PASSWORD:-}" ]; then
  printf '%s: ' "$(msg "Password for '$user' (min 8 characters)" "Password untuk '$user' (min 8 karakter)")"
  read -r -s first; echo
  printf '%s: ' "$(msg 'Repeat password' 'Ulangi password')"
  read -r -s second; echo
  [ "$first" = "$second" ] || kaito_die "Passwords do not match." "Password tidak sama."
  MAC_PASSWORD="$first"
fi
export MAC_PASSWORD KAITO_USERNAME="$user" KAITO_DESKTOP="$desktop" KAITO_VNC_LEGACY="$vnc_legacy"

# ---- 1) access --------------------------------------------------------------
bash "$HERE/setup-access.sh"
unset MAC_PASSWORD first second

# ---- 2) Tailscale (optional) --------------------------------------------------
address=''
if [ -n "$ts_key" ]; then
  TAILSCALE_AUTHKEY="$ts_key" KAITO_TS_HOSTNAME="$ts_host" bash "$HERE/tunnel-tailscale.sh"
  address="$(tailscale ip -4 2>/dev/null | head -n 1 || true)"
fi

# ---- 3) tuning + booster ------------------------------------------------------
[ "$tune" = off ] || bash "$HERE/tune.sh" "$tune"
[ "$booster" = off ] || KAITO_KEEP="$keep" bash "$HERE/booster.sh" "$booster"

# ---- done -------------------------------------------------------------------
if [ -z "$address" ]; then
  address="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || hostname)"
fi
echo
echo "=============================================="
echo " $(msg 'Kaito macOS is ready' 'Kaito macOS siap')"
echo "   ssh $user@$address"
[ "$desktop" = true ] && echo "   vnc://$address   ($(msg 'Finder > Go > Connect to Server (Cmd+K)' 'Finder > Go > Connect to Server (Cmd+K)'))"
echo "=============================================="
echo "$(msg \
  'Over the internet prefer Tailscale instead of exposing ports 22/5900. If Screen Sharing did not start, enable it in System Settings > General > Sharing.' \
  'Lewat internet utamakan Tailscale daripada membuka port 22/5900. Jika Screen Sharing tidak aktif, nyalakan di System Settings > General > Sharing.')"
