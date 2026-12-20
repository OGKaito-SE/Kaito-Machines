#!/usr/bin/env bash
set -euo pipefail

log() { printf '[%s UTC] [capture] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

RDP_PASSWORD="${RDP_PASSWORD:-}"
SNAPSHOT_KEY="${SNAPSHOT_KEY:-}"

TAG_PREFIX="${DOCKUR_SNAPSHOT_TAG:-win11-snapshot-v1}"
TAG="${TAG_PREFIX}-$(date -u +%Y%m%d%H%M%S)"
STORAGE="$GITHUB_WORKSPACE/win11-storage"
OUT="$GITHUB_WORKSPACE/.snapshot-out"

command -v zstd >/dev/null 2>&1 || { sudo apt-get update -qq && sudo apt-get install -y -qq zstd; }
command -v gh >/dev/null 2>&1 || { log "ERROR: gh CLI not found on this runner."; exit 1; }
export GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
[ -n "$GH_TOKEN" ] || { log "ERROR: GITHUB_TOKEN missing for release upload."; exit 1; }
command -v openssl >/dev/null 2>&1 || { log "ERROR: openssl not found on this runner."; exit 1; }
if [ -n "${SNAPSHOT_KEY:-}" ]; then
  [ "${#SNAPSHOT_KEY}" -ge 8 ] || { log "ERROR: SNAPSHOT_KEY secret is shorter than 8 characters; refusing to capture."; exit 1; }
  KEY_ENV="SNAPSHOT_KEY"
elif [ "${#RDP_PASSWORD}" -ge 8 ]; then
  KEY_ENV="RDP_PASSWORD"
  log "WARN: SNAPSHOT_KEY secret not set; encrypting with the legacy RDP_PASSWORD fallback. Set SNAPSHOT_KEY to decouple snapshot encryption from the RDP password."
else
  log "ERROR: neither SNAPSHOT_KEY nor RDP_PASSWORD (>=8 chars) is set; refusing to capture an unencrypted snapshot."
  exit 1
fi
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"

if [ ! -f "$GITHUB_WORKSPACE/.setup-ready" ]; then
  log "Setup did not complete successfully in this run; skipping snapshot capture."
  exit 0
fi

docker stop --time 30 kaito-win11 >/dev/null 2>&1 || true

if ! compgen -G "$STORAGE/*.img" >/dev/null && ! compgen -G "$STORAGE/*.qcow2" >/dev/null; then
  log "ERROR: no disk image in win11-storage; nothing to capture."
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT"
ARCHIVE="$OUT/win11-storage.tar.zst"

log "Packing disk image (zstd, sparse-aware, ISO excluded)..."
tar --zstd --sparse -cf "$ARCHIVE" \
  --exclude='./windows.iso' --exclude='*.iso' \
  -C "$STORAGE" .

log "Encrypting archive (AES-256-CBC, PBKDF2 200k iterations, key from $KEY_ENV secret)..."
ENC="$OUT/win11-storage.tar.zst.enc"
openssl enc -aes-256-cbc -salt -pbkdf2 -iter 200000 -pass env:"$KEY_ENV" \
  -in "$ARCHIVE" -out "$ENC"
rm -f "$ARCHIVE"
ARCHIVE="$ENC"

(cd "$OUT" && sha256sum win11-storage.tar.zst.enc >win11-storage.tar.zst.enc.sha256)
log "Encrypted archive: $(du -h "$ARCHIVE" | cut -f1) (sha256 recorded)"

split -b 1900M -d -a 3 "$ARCHIVE" "$OUT/win11-storage.tar.zst.enc.part-"
rm -f "$ARCHIVE"

mapfile -t FILES < <(find "$OUT" -maxdepth 1 -type f | sort)
printf 'Uploading %s parts + checksum to release %s...\n' "$(( ${#FILES[@]} - 1 ))" "$TAG" | while read -r l; do log "$l"; done

RELEASE_ID="$(gh api "repos/${GITHUB_REPOSITORY}/releases/tags/${TAG}" --jq .id 2>/dev/null || echo "")"
if [ -n "$RELEASE_ID" ]; then
  log "Release exists (id=$RELEASE_ID); removing old snapshot assets..."
  for aid in $(gh api "repos/${GITHUB_REPOSITORY}/releases/${RELEASE_ID}/assets?per_page=100" \
      --jq '.[] | select(.name | startswith("win11-storage.")) | .id'); do
    gh api -X DELETE "repos/${GITHUB_REPOSITORY}/releases/assets/${aid}" >/dev/null
  done
  gh release upload "$TAG" "${FILES[@]}" --clobber
else
  gh release create "$TAG" "${FILES[@]}" \
    --title "Windows 11 Dockur snapshot" --prerelease \
    --notes "ENCRYPTED (AES-256-CBC, SNAPSHOT_KEY secret; legacy captures used RDP_PASSWORD) pre-installed Windows 11 disk for runner=windows-11-dockur (dockur_snapshot=release:${TAG}). CONTAINS USER DATA - keep this repository PRIVATE."
fi

ASSETS="$(gh api "repos/${GITHUB_REPOSITORY}/releases/tags/${TAG}" \
  --jq '[.assets[].name] | join(" ")' 2>/dev/null || echo "")"
case " $ASSETS " in
  *" win11-storage.tar.zst.enc "*|*" win11-storage.tar.zst.enc.part-000 "*)
    log "Verified release $TAG assets: $ASSETS" ;;
  *)
    log "ERROR: snapshot upload verification failed for release $TAG (assets: ${ASSETS:-none})."
    echo "::error title=Snapshot capture failed::Release $TAG does not contain win11-storage.tar.zst.enc assets after upload."
    exit 1 ;;
esac

printf '%s' "$TAG" >"$GITHUB_WORKSPACE/.snapshot-captured"
log "Snapshot published to release $TAG (${#FILES[@]} files). Later runs: set dockur_snapshot=release:${TAG}."
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  echo "- Snapshot captured to release $TAG" >>"$GITHUB_STEP_SUMMARY"
fi
ls -lh "$OUT"
