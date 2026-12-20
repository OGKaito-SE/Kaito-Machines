#!/usr/bin/env bash
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

if command -v tailscale >/dev/null 2>&1; then sudo tailscale logout >/dev/null 2>&1; fi
pkill -x caffeinate >/dev/null 2>&1

if [ "$(kaito_lower "${KAITO_SAVE_FILES:-false}")" = true ]; then
  user="${KAITO_USERNAME:-runner}"
  dest="${RUNNER_TEMP:-/tmp}/kaito-files"
  mkdir -p "$dest"
  for folder in Desktop Documents; do
    src="/Users/$user/$folder"
    [ -d "$src" ] && sudo cp -R "$src" "$dest/$folder" 2>/dev/null
  done
  sudo chown -R "$(id -u):$(id -g)" "$dest" 2>/dev/null
  kaito_info "Desktop and Documents collected for upload" "Desktop dan Documents dikumpulkan untuk diunggah"
fi
kaito_info "Cleanup done - session ended" "Pembersihan selesai - sesi berakhir"
exit 0
