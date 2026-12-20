#!/usr/bin/env bash
# Kaito-Machine: delete a few old completed runs of kaito-dockur.yml, keeping the
# newest KEEP runs. Best-effort; the workflow step is continue-on-error.
set -uo pipefail

export GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
REPO="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
WF="kaito-dockur.yml"
KEEP="${KEEP_RUNS:-5}"
MAX_DELETE="${CLEANUP_MAX:-3}"
case "$KEEP" in ''|*[!0-9]*) KEEP=5 ;; esac
case "$MAX_DELETE" in ''|*[!0-9]*) MAX_DELETE=3 ;; esac

log() { printf '[%s UTC] [cleanup] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

command -v gh >/dev/null 2>&1 || { log "gh not found; skipping cleanup."; exit 0; }

IDS="$(gh api "repos/${REPO}/actions/workflows/${WF}/runs?per_page=25" \
  --jq "[.workflow_runs[] | select(.status==\"completed\") | .id][${KEEP}:${KEEP}+${MAX_DELETE}][]" \
  2>/dev/null || true)"

count=0
for id in $IDS; do
  count=$((count + 1))
  log "Deleting old run $id..."
  gh api -X DELETE "repos/${REPO}/actions/runs/${id}" >/dev/null 2>&1 || true
  sleep 1
done
log "Cleanup done (${count} run(s) deleted, keeping newest ${KEEP})."
