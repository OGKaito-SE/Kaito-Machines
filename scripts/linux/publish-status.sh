#!/usr/bin/env bash
# Kaito-Machine: publish out/rdp-status.json to the `status` branch of this
# repo (rdp-status.json + out/rdp-status.json) via the Contents API.
# The file is written by setup-access.sh and contains no secrets.
set -euo pipefail

export GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
REPO="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
BRANCH="${STATUS_BRANCH:-status}"
FILE="$GITHUB_WORKSPACE/out/rdp-status.json"

log() { printf '[%s UTC] [publish-status] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

# jq builds/validates every payload below; install it if missing.
if ! command -v jq >/dev/null 2>&1; then
  log "Installing jq..."
  sudo apt-get update -qq && sudo apt-get install -y -qq jq
fi

[ -f "$FILE" ] || { log "No $FILE; skipping publish."; exit 0; }
jq empty "$FILE"

# STATUS_ACTIVE=false republishes the same status with active:false (the
# workflow runs this at session end so dashboards stop showing a dead VM).
PUBLISH_FILE="$FILE"
if [ "${STATUS_ACTIVE:-true}" = "false" ]; then
  TMP_PUBLISH_FILE="$(mktemp)"
  trap 'rm -f "$TMP_PUBLISH_FILE"' EXIT
  jq '.active = false' "$FILE" >"$TMP_PUBLISH_FILE"
  PUBLISH_FILE="$TMP_PUBLISH_FILE"
  log "STATUS_ACTIVE=false: publishing status with active=false."
fi

SHA="$(gh api "repos/${REPO}/git/ref/heads/${BRANCH}" --jq .object.sha 2>/dev/null || echo "")"
if [ -z "$SHA" ]; then
  BASE_BRANCH="$(gh api "repos/${REPO}" --jq .default_branch 2>/dev/null || echo main)"
  [ -n "$BASE_BRANCH" ] || BASE_BRANCH="main"
  BASE_SHA="$(gh api "repos/${REPO}/git/ref/heads/${BASE_BRANCH}" --jq .object.sha)"
  gh api -X POST "repos/${REPO}/git/refs" -f ref="refs/heads/${BRANCH}" -f sha="$BASE_SHA" >/dev/null
  log "Created status branch from ${BASE_BRANCH}."
fi

B64="$(base64 -w0 "$PUBLISH_FILE")"
for path in rdp-status.json out/rdp-status.json; do
  EXISTING="$(gh api "repos/${REPO}/contents/${path}?ref=${BRANCH}" --jq .sha 2>/dev/null || echo "")"
  PAYLOAD="$(mktemp)"
  jq -n --arg content "$B64" --arg branch "$BRANCH" \
    --arg msg "rdp status run ${GITHUB_RUN_ID:-}" --arg sha "$EXISTING" \
    '{message: $msg, content: $content, branch: $branch}
     + (if $sha != "" then {sha: $sha} else {} end)' >"$PAYLOAD"
  gh api -X PUT "repos/${REPO}/contents/${path}" --input "$PAYLOAD" >/dev/null
  rm -f "$PAYLOAD"
  log "Published $path to $BRANCH."
done
