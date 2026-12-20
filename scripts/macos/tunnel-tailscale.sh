#!/usr/bin/env bash
set -Eeuo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

key="$(kaito_secret TAILSCALE_AUTHKEY)"
[ -n "$key" ] || kaito_die \
  "TAILSCALE_AUTHKEY is missing (create one at https://login.tailscale.com/admin/settings/keys)." \
  "TAILSCALE_AUTHKEY belum diisi (buat di https://login.tailscale.com/admin/settings/keys)."
kaito_mask "$key"

if ! command -v tailscale >/dev/null 2>&1; then
  kaito_info "Installing Tailscale ..." "Memasang Tailscale ..."
  mkdir -p /tmp/kaito
  kaito_brew install tailscale >/tmp/kaito/brew-tailscale.log 2>&1 \
    || kaito_die "brew could not install Tailscale (see /tmp/kaito/brew-tailscale.log)." "brew gagal memasang Tailscale (lihat /tmp/kaito/brew-tailscale.log)."
fi

sudo tailscaled install-system-daemon 2>&1 | sudo tee /tmp/kaito/tailscaled.log >/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10; do
  [ -S /var/run/tailscaled.socket ] && break
  sleep 1
done

name="${KAITO_TS_HOSTNAME:-}"
[ -n "$name" ] || name="kaito-mac-${GITHUB_RUN_ID:-local}"

mkdir -p /tmp/kaito
key_file="$(mktemp /tmp/kaito/ts-auth.XXXXXX)"
chmod 600 "$key_file"
printf '%s' "$key" >"$key_file"
if ! sudo tailscale up --authkey="file:$key_file" --hostname="$name" --accept-dns=false --reset; then
  rm -f "$key_file"
  kaito_die "tailscale up failed - check the auth key (see /tmp/kaito/tailscaled.log)." "tailscale up gagal - periksa auth key (lihat /tmp/kaito/tailscaled.log)."
fi
rm -f "$key_file"

ip=''
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
  ip="$(tailscale ip -4 2>/dev/null | head -n 1 || true)"
  [ -n "$ip" ] && break
  sleep 2
done
[ -n "$ip" ] || kaito_die "Could not get a Tailscale IP." "Gagal mendapatkan IP Tailscale."

kaito_output host "$ip"
kaito_output name "$name"
kaito_info "Tailscale ready: $ip ($name)" "Tailscale siap: $ip ($name)"
