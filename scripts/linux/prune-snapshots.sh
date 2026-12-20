#!/usr/bin/env bash
# Kaito-Machine: prune old timestamped snapshot releases, keeping the newest
# SNAPSHOT_KEEP (default 3) releases whose tag is $DOCKUR_SNAPSHOT_TAG or
# starts with "$DOCKUR_SNAPSHOT_TAG-". Runs in the workflow only after a
# successful capture (marker file present); the just-captured release is
# always kept. Best-effort: the workflow step is continue-on-error.
set -euo pipefail

export GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
REPO="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
TAG_PREFIX="${DOCKUR_SNAPSHOT_TAG:-win11-snapshot-v1}"
KEEP="${SNAPSHOT_KEEP:-3}"
case "$KEEP" in ''|*[!0-9]*) KEEP=3 ;; esac
[ "$KEEP" -lt 1 ] && KEEP=1

log() { printf '[%s UTC] [prune] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

command -v gh >/dev/null 2>&1 || { log "gh not found; skipping snapshot prune."; exit 0; }
if ! command -v jq >/dev/null 2>&1; then
  log "Installing jq..."
  sudo apt-get update -qq && sudo apt-get install -y -qq jq
fi

CAPTURED_TAG=""
if [ -f "$GITHUB_WORKSPACE/.snapshot-captured" ]; then
  CAPTURED_TAG="$(cat "$GITHUB_WORKSPACE/.snapshot-captured" 2>/dev/null || true)"
fi

RELEASES_JSON="$(gh api "repos/${REPO}/releases?per_page=100")"
mapfile -t LINES < <(printf '%s' "$RELEASES_JSON" | jq -r --arg prefix "$TAG_PREFIX" '
  [.[] | select(.tag_name == $prefix or (.tag_name | startswith($prefix + "-")))
   | {id, tag_name, created_at}]
  | sort_by(.created_at) | reverse
  | .[] | "\(.id) \(.tag_name)"')

TOTAL="${#LINES[@]}"
log "Snapshot releases matching prefix '$TAG_PREFIX': $TOTAL (keeping newest $KEEP)"
if [ "$TOTAL" -le "$KEEP" ]; then
  log "Nothing to prune."
  exit 0
fi

COUNT=0
DELETED=0
for LINE in "${LINES[@]}"; do
  COUNT=$((COUNT + 1))
  ID="${LINE%% *}"
  TAG="${LINE#* }"
  TAG="${TAG//$'\r'/}"
  [ "$COUNT" -le "$KEEP" ] && continue
  if [ -n "$CAPTURED_TAG" ] && [ "$TAG" = "$CAPTURED_TAG" ]; then
    log "Keeping $TAG (captured this run) despite age rank $COUNT."
    continue
  fi
  log "Deleting old snapshot release $TAG (id=$ID)..."
  gh api -X DELETE "repos/${REPO}/releases/${ID}" >/dev/null
  DELETED=$((DELETED + 1))
done
log "Pruned $DELETED old snapshot release(s) (kept newest $KEEP)."
