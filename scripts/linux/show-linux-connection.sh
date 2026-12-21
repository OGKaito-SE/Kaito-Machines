#!/usr/bin/env bash
set -euo pipefail

DESKTOP_USER="${DESKTOP_USER:-runner}"
LINUX_DISTRO="${LINUX_DISTRO:-Ubuntu 24.04 (XFCE)}"
TAILSCALE_IP="$(tailscale ip -4 | head -n1)"
case "$TAILSCALE_IP" in
  100.*) ;;
  *) echo 'ERROR: no Tailscale IPv4 address is available.' >&2; exit 1 ;;
esac

printf '%s desktop is ready.\n' "$LINUX_DISTRO"
printf 'RDP address: %s:3389\n' "$TAILSCALE_IP"
printf 'Username: %s\n' "$DESKTOP_USER"
printf 'Password: the LINUX_PASSWORD repository secret (not printed).\n'
printf 'Access is restricted to the Tailscale interface.\n'

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    printf '### %s desktop ready\n' "$LINUX_DISTRO"
    printf -- '- RDP address: `%s:3389` (Tailscale only)\n' "$TAILSCALE_IP"
    printf -- '- Username: `%s`\n' "$DESKTOP_USER"
    printf '%s\n' '- Password: the `LINUX_PASSWORD` repository secret (not printed)'
    printf '%s\n' '- Session data is temporary and will be deleted when this runner shuts down.'
  } >>"$GITHUB_STEP_SUMMARY"
fi
