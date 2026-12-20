#!/usr/bin/env bash
set -euo pipefail

DESKTOP_USER="${DESKTOP_USER:-runner}"
TAILSCALE_IP="$(tailscale ip -4 | head -n1)"
case "$TAILSCALE_IP" in
  100.*) ;;
  *) echo "ERROR: no Tailscale IPv4 address is available." >&2; exit 1 ;;
esac

printf 'Ubuntu 24.04 XFCE desktop is ready.\n'
printf 'RDP address: %s:3389\n' "$TAILSCALE_IP"
printf 'Username: %s\n' "$DESKTOP_USER"
printf 'Password: the LINUX_PASSWORD repository secret (not printed).\n'
printf 'Access is restricted to the Tailscale interface.\n'

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo '### Ubuntu 24.04 XFCE desktop ready'
    echo "- RDP address: \`$TAILSCALE_IP:3389\` (Tailscale only)"
    echo "- Username: \`$DESKTOP_USER\`"
    echo '- Password: the `LINUX_PASSWORD` repository secret (not printed)'
    echo '- Session data is temporary and will be deleted when this runner shuts down.'
  } >>"$GITHUB_STEP_SUMMARY"
fi
