#!/usr/bin/env bash
set -Eeuo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

host="${KZ_HOST:?KZ_HOST is required}"
name="${KZ_NAME:-}"
user="${KZ_USERNAME:-runner}"
desktop="$(kz_lower "${KZ_DESKTOP:-true}")"
duration="${KZ_DURATION:-330}"
title="$(msg 'Kazama macOS is ready' 'Kazama macOS siap')"

gui=''
if [ "$desktop" = true ]; then
  gui="$(msg \
    "**Screen (experimental):** in Finder press Cmd+K and open \`vnc://${host}\` (or use any VNC viewer with the legacy password). If the screen stays black, macOS needs the *Screen Recording* permission for Screen Sharing — SSH always works." \
    "**Layar (eksperimental):** di Finder tekan Cmd+K lalu buka \`vnc://${host}\` (atau pakai VNC viewer dengan password legacy). Jika layar tetap hitam, macOS butuh izin *Screen Recording* untuk Screen Sharing — SSH selalu berfungsi.")"
fi
how="$(msg \
  "1. Make sure **Tailscale** is running on your device and signed in to the same tailnet.
2. Connect with SSH:" \
  "1. Pastikan **Tailscale** aktif di perangkat Anda dan masuk ke tailnet yang sama.
2. Hubungkan dengan SSH:")"
pw="$(msg 'password = your `MAC_PASSWORD` secret' 'password = secret `MAC_PASSWORD` Anda')"
ending="$(msg \
  "This session lasts at most **${duration} minutes**. Cancel the workflow run to stop it earlier. Everything on this machine is erased when it ends." \
  "Sesi ini berlangsung maksimal **${duration} menit**. Batalkan workflow run untuk menghentikan lebih awal. Semua data di mesin ini terhapus saat sesi berakhir.")"

kz_summary "## 🖥️ ${title}

| | |
|---|---|
| **Runner** | \`${KZ_MACOS:-macos}\` |
| **Address (Tailscale)** | \`${host}\`${name:+ (\`${name}\`)} |
| **Username** | \`${user}\` |

${how}

\`\`\`bash
ssh ${user}@${host}
\`\`\`

${pw}

${gui}

${ending}

— *Kazama · @kazamaofficial-git*"

echo
echo "=============================================="
echo " ${title}"
echo "   ssh ${user}@${host}"
[ "$desktop" = true ] && echo "   vnc://${host}   ($(msg 'experimental' 'eksperimental'))"
echo "   $(msg 'Password: MAC_PASSWORD' 'Password: MAC_PASSWORD')"
echo "=============================================="
