#!/usr/bin/env bash
# Kaito-Machine: compare every pinned upstream (Dockur digest, bore/ngrok/
# Tailscale downloads, Git/Python/Node versions) against upstream reality.
# Exit 1 + a list when drift is confirmed; fetch failures are warnings only
# (a network blip must not look like drift). With DRIFT_OPEN_ISSUE=1 and a
# GH_TOKEN it opens one "[upstream-drift]" issue when drift is found and no
# open issue with that title exists. Runs weekly via
# .github/workflows/upstream-drift-check.yml.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$REPO_ROOT"

log() { printf '[%s UTC] [drift] %s\n' "$(date -u +%H:%M:%S)" "$*"; }
warn() { log "WARN: $*"; }
DRIFT=()
drift() { DRIFT+=("$1"); log "DRIFT: $1"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if ! command -v jq >/dev/null 2>&1; then
  log "jq not found; trying to install it..."
  sudo apt-get update -qq && sudo apt-get install -y -qq jq || true
fi
command -v jq >/dev/null 2>&1 || { warn "jq unavailable; skipping drift check (cannot parse upstream JSON)."; exit 0; }

extract() { grep -oE "$2" "$1" 2>/dev/null | head -n1 || true; }

check_hash_download() {
  # $1 label, $2 url, $3 pinned sha256
  local label="$1" url="$2" pinned="$3" outfile="$TMP/dl.bin" actual
  if [ -z "$url" ] || [ -z "$pinned" ]; then warn "$label: could not extract pinned url/sha from repo; skipping."; return; fi
  if ! curl -fsSL --retry 2 --max-time 300 -o "$outfile" "$url"; then
    warn "$label: download failed ($url); skipping hash check."; return
  fi
  actual="$(sha256sum "$outfile" | awk '{print $1}')"
  if [ "$actual" != "$pinned" ]; then
    drift "$label: downloaded SHA256 $actual != pinned $pinned ($url)"
  else
    log "$label: SHA256 OK (pinned)"
  fi
}

# --- Dockur image digest ---
PINNED_DOCKUR="$(extract scripts/linux/setup-win11-dockur.sh 'dockurr/windows@sha256:[a-f0-9]{64}' | sed 's/.*@//')"
LATEST_DOCKUR="$(curl -fsSL --retry 2 --max-time 60 https://hub.docker.com/v2/repositories/dockurr/windows/tags/latest 2>/dev/null | jq -r '.digest // empty' | tr -d '\r' || true)"
if [ -n "$PINNED_DOCKUR" ] && [ -n "$LATEST_DOCKUR" ]; then
  if [ "$PINNED_DOCKUR" != "$LATEST_DOCKUR" ]; then
    drift "dockurr/windows: pinned digest $PINNED_DOCKUR != latest $LATEST_DOCKUR (bump DOCKUR_IMAGE in setup-win11-dockur.sh after testing)"
  else
    log "dockurr/windows: digest current"
  fi
else
  warn "dockurr/windows: could not resolve pinned/latest digest (pinned=$PINNED_DOCKUR latest=$LATEST_DOCKUR)"
fi

# --- bore (pinned asset integrity) ---
BORE_SHA="$(extract scripts/linux/setup-access.sh 'bore_sha256="[a-f0-9]{64}"' | cut -d'"' -f2)"
BORE_URL="$(extract scripts/linux/setup-access.sh 'https://github\.com/ekzhang/bore/releases/download/[^"]+')"
check_hash_download "bore v0.6.0 asset" "$BORE_URL" "$BORE_SHA"

# --- ngrok (stable channel hash) ---
NGROK_SHA="$(extract scripts/linux/setup-access.sh 'NGROK_SHA256="[a-f0-9]{64}"' | cut -d'"' -f2)"
NGROK_URL="$(extract scripts/linux/setup-access.sh 'https://bin\.equinox\.io/[^" ]+')"
check_hash_download "ngrok stable" "$NGROK_URL" "$NGROK_SHA"

# --- Tailscale (pinned version integrity + newer release available?) ---
TS_PINNED_VER="$(extract scripts/linux/setup-access.sh 'TAILSCALE_VERSION="[0-9.]+"' | cut -d'"' -f2)"
TS_PINNED_SHA="$(extract scripts/linux/setup-access.sh 'TAILSCALE_SHA256="[a-f0-9]{64}"' | cut -d'"' -f2)"
if [ -n "$TS_PINNED_VER" ]; then
  check_hash_download "Tailscale $TS_PINNED_VER tarball" \
    "https://pkgs.tailscale.com/stable/tailscale_${TS_PINNED_VER}_amd64.tgz" "$TS_PINNED_SHA"
  TS_LATEST_VER="$(curl -fsSL --retry 2 --max-time 60 https://pkgs.tailscale.com/stable/ 2>/dev/null \
    | grep -oE 'tailscale_[0-9]+\.[0-9]+\.[0-9]+_amd64\.tgz' | sed 's/tailscale_//; s/_amd64\.tgz//' | sort -t. -k1,1nr -k2,2nr -k3,3nr | head -n1 | tr -d '\r' || true)"
  if [ -n "$TS_LATEST_VER" ] && [ "$TS_LATEST_VER" != "$TS_PINNED_VER" ]; then
    drift "Tailscale: pinned $TS_PINNED_VER != latest $TS_LATEST_VER (bump TAILSCALE_VERSION/SHA256 in setup-access.sh)"
  elif [ -n "$TS_LATEST_VER" ]; then
    log "Tailscale: version current ($TS_PINNED_VER)"
  else
    warn "Tailscale: could not determine latest version from pkgs listing"
  fi
else
  warn "Tailscale: pinned version not found in setup-access.sh"
fi

# --- Git for Windows (newer release available?) ---
GIT_PINNED_FILE="$(extract oem/install-dev-tools.ps1 'Git-[0-9.]+-64-bit\.exe')"
GIT_PINNED_VER="$(printf '%s' "$GIT_PINNED_FILE" | sed 's/Git-//; s/-64-bit\.exe//')"
GIT_LATEST_TAG="$(curl -fsSL --retry 2 --max-time 60 https://api.github.com/repos/git-for-windows/git/releases/latest 2>/dev/null | jq -r '.tag_name // empty' | tr -d '\r' || true)"
GIT_LATEST_VER="$(printf '%s' "$GIT_LATEST_TAG" | sed 's/^v//; s/\.windows\././')"
if [ -n "$GIT_PINNED_VER" ] && [ -n "$GIT_LATEST_VER" ]; then
  if [ "$GIT_PINNED_VER" != "$GIT_LATEST_VER" ]; then
    drift "Git for Windows: pinned $GIT_PINNED_VER != latest $GIT_LATEST_VER (bump pins in oem/install-dev-tools.ps1)"
  else
    log "Git for Windows: version current ($GIT_PINNED_VER)"
  fi
else
  warn "Git for Windows: could not resolve pinned/latest version"
fi

# --- Node.js LTS (newer release available?) ---
NODE_PINNED_FILE="$(extract oem/install-dev-tools.ps1 'node-v[0-9.]+-x64\.msi')"
NODE_PINNED_VER="$(printf '%s' "$NODE_PINNED_FILE" | sed 's/node-//; s/-x64\.msi//')"
NODE_LATEST_VER="$(curl -fsSL --retry 2 --max-time 60 https://nodejs.org/dist/index.json 2>/dev/null | jq -r '[.[] | select(.lts)][0].version // empty' | tr -d '\r' || true)"
if [ -n "$NODE_PINNED_VER" ] && [ -n "$NODE_LATEST_VER" ]; then
  if [ "$NODE_PINNED_VER" != "$NODE_LATEST_VER" ]; then
    drift "Node.js LTS: pinned $NODE_PINNED_VER != latest $NODE_LATEST_VER (bump pins in oem/install-dev-tools.ps1)"
  else
    log "Node.js LTS: version current ($NODE_PINNED_VER)"
  fi
else
  warn "Node.js: could not resolve pinned/latest LTS version"
fi

# --- Python (newer release with a Windows installer available?) ---
PY_PINNED_FILE="$(extract oem/install-dev-tools.ps1 'python-[0-9.]+-amd64\.exe')"
PY_PINNED_VER="$(printf '%s' "$PY_PINNED_FILE" | sed 's/python-//; s/-amd64\.exe//')"
PY_LATEST_VER=""
PY_CANDIDATES="$(curl -fsSL --retry 2 --max-time 60 https://www.python.org/ftp/python/ 2>/dev/null \
  | grep -oE 'href="3\.[0-9]+\.[0-9]+/"' | sed 's/href="//; s/"$//; s:/$::' | sort -t. -k1,1nr -k2,2nr -k3,3nr | head -n 8 | tr -d '\r' || true)"
for cand in $PY_CANDIDATES; do
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 30 -I "https://www.python.org/ftp/python/$cand/python-$cand-amd64.exe" || true)"
  if [ "$code" = "200" ]; then PY_LATEST_VER="$cand"; break; fi
done
if [ -n "$PY_PINNED_VER" ] && [ -n "$PY_LATEST_VER" ]; then
  if [ "$PY_PINNED_VER" != "$PY_LATEST_VER" ]; then
    drift "Python: pinned $PY_PINNED_VER != latest usable $PY_LATEST_VER (bump pins in oem/install-dev-tools.ps1)"
  else
    log "Python: version current ($PY_PINNED_VER)"
  fi
else
  warn "Python: could not resolve pinned/latest usable version"
fi

# --- Report ---
if [ "${#DRIFT[@]}" -eq 0 ]; then
  log "All pins current. No drift detected."
  exit 0
fi

REPORT="$TMP/drift-report.md"
{
  echo "Upstream drift detected on $(date -u +%Y-%m-%dT%H:%M:%SZ) (run $GITHUB_RUN_ID):"
  echo
  for entry in "${DRIFT[@]}"; do echo "- $entry"; done
  echo
  echo "Bump the affected pins deliberately, test with a session run, and close this issue."
} >"$REPORT"
cat "$REPORT"

if [ "${DRIFT_OPEN_ISSUE:-}" = "1" ] && [ -n "${GH_TOKEN:-${GITHUB_TOKEN:-}}" ] && command -v gh >/dev/null 2>&1; then
  export GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
  EXISTING="$(gh issue list --search '"[upstream-drift]" in:title' --state open --json number --jq 'length' 2>/dev/null || echo 0)"
  if [ "$EXISTING" = "0" ]; then
    gh issue create --title "[upstream-drift] Pinned dependencies outdated" --body-file "$REPORT" \
      && log "Opened upstream-drift issue." || warn "Failed to open upstream-drift issue"
  else
    log "Open upstream-drift issue already exists; not opening a duplicate."
  fi
fi

exit 1
