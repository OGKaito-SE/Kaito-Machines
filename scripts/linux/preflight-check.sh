#!/usr/bin/env bash
# Kaito-Machine: fail-fast secret/input check. Runs before the snapshot restore
# and Windows install so a missing secret fails in seconds instead of after
# a 30-90 minute install. Never prints secret values (presence only).
set -euo pipefail

log() { printf '[%s UTC] [preflight] %s\n' "$(date -u +%H:%M:%S)" "$*"; }
fail() { log "ERROR: $*"; exit 1; }

# Defaults so length checks are safe under set -u (note: ${#VAR:-} is a
# bad substitution in bash; default first, then measure).
RDP_PASSWORD="${RDP_PASSWORD:-}"
SNAPSHOT_KEY="${SNAPSHOT_KEY:-}"
TAILSCALE_AUTH_KEY="${TAILSCALE_AUTH_KEY:-}"
NGROK_AUTH_TOKEN="${NGROK_AUTH_TOKEN:-}"

ACCESS_MODE="$(printf '%s' "${ACCESS:-tailscale}" | tr '[:upper:]' '[:lower:]')"

case "$ACCESS_MODE" in
  tailscale|bore|ngrok) ;;
  *) fail "unknown ACCESS mode '$ACCESS_MODE' (expected tailscale|bore|ngrok)." ;;
esac

[ "${#RDP_PASSWORD}" -ge 8 ] \
  || fail "RDP_PASSWORD secret is missing or shorter than 8 characters. Set it under Settings > Secrets and variables > Actions."

case "$ACCESS_MODE" in
  tailscale)
    [ -n "${TAILSCALE_AUTH_KEY:-}" ] \
      || fail "TAILSCALE_AUTH_KEY secret missing (required for access=tailscale). Set it under Settings > Secrets and variables > Actions, or dispatch with access=bore/ngrok."
    ;;
  ngrok)
    [ -n "${NGROK_AUTH_TOKEN:-}" ] \
      || fail "NGROK_AUTH_TOKEN secret missing (required for access=ngrok). Set it under Settings > Secrets and variables > Actions, or dispatch with access=tailscale/bore."
    ;;
  bore)
    log "access=bore needs no token secret (falls back to tailscale/ngrok at runtime only if those secrets are set)."
    ;;
esac

# Optional snapshot encryption key: when set it must be usable; when unset,
# capture/restore fall back to the legacy RDP_PASSWORD-derived key.
if [ -n "${SNAPSHOT_KEY:-}" ] && [ "${#SNAPSHOT_KEY}" -lt 8 ]; then
  fail "SNAPSHOT_KEY secret is set but shorter than 8 characters. Use a longer value, or remove SNAPSHOT_KEY to fall back to the legacy RDP_PASSWORD snapshot key."
fi

if [ -n "${SNAPSHOT_KEY:-}" ]; then
  KEY_MODE="SNAPSHOT_KEY"
else
  KEY_MODE="legacy RDP_PASSWORD fallback (set SNAPSHOT_KEY to decouple snapshot encryption from the RDP password)"
fi

log "Preflight OK (access=$ACCESS_MODE, RDP_PASSWORD set, snapshot key: $KEY_MODE)."
