#!/usr/bin/env bash
set -Eeuo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

key="$(kz_secret TAILSCALE_AUTHKEY)"
[ -n "$key" ] || kz_die \
  "TAILSCALE_AUTHKEY is missing (create one at https://login.tailscale.com/admin/settings/keys)." \
  "TAILSCALE_AUTHKEY belum diisi (buat di https://login.tailscale.com/admin/settings/keys)."
kz_mask "$key"

if ! command -v tailscale >/dev/null 2>&1; then
  kz_info "Installing Tailscale ..." "Memasang Tailscale ..."
  mkdir -p /tmp/kazama
  kz_brew install tailscale >/tmp/kazama/brew-tailscale.log 2>&1 \
    || kz_die "brew could not install Tailscale (see /tmp/kazama/brew-tailscale.log)." "brew gagal memasang Tailscale (lihat /tmp/kazama/brew-tailscale.log)."
fi

sudo tailscaled install-system-daemon 2>&1 | sudo tee /tmp/kazama/tailscaled.log >/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10; do
  [ -S /var/run/tailscaled.socket ] && break
  sleep 1
done

name="${KZ_TS_HOSTNAME:-}"
[ -n "$name" ] || name="kaito-mac-${GITHUB_RUN_ID:-local}"

if ! sudo tailscale up --authkey="$key" --hostname="$name" --accept-dns=false --reset; then
  kz_die "tailscale up failed - check the auth key (see /tmp/kazama/tailscaled.log)." "tailscale up gagal - periksa auth key (lihat /tmp/kazama/tailscaled.log)."
fi

ip=''
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
  ip="$(tailscale ip -4 2>/dev/null | head -n 1 || true)"
  [ -n "$ip" ] && break
  sleep 2
done
[ -n "$ip" ] || kz_die "Could not get a Tailscale IP." "Gagal mendapatkan IP Tailscale."

kz_output host "$ip"
kz_output name "$name"
kz_info "Tailscale ready: $ip ($name)" "Tailscale siap: $ip ($name)"
