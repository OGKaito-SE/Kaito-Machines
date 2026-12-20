#!/usr/bin/env bash
# Kaito-Machine: restore a pre-installed Dockur Windows disk into
# $GITHUB_WORKSPACE/win11-storage so setup-win11-dockur.sh boots it
# directly (no ISO download, no Windows Setup) on every run.
#
# $DOCKUR_SNAPSHOT forms:
#   auto           latest release (newest first) that carries snapshot
#                  assets; if none exists, fresh install (exit 0)
#   release:<tag>  assets named win11-storage.tar.zst.enc[.part-NNN] (+ optional
#                  win11-storage.tar.zst.enc.sha256), AES-256 encrypted with
#                  the SNAPSHOT_KEY secret (legacy captures: RDP_PASSWORD),
#                  on release <tag> of THIS repo. Legacy unencrypted
#                  win11-storage.tar.zst[.part-NNN] assets also work.
#   release        same, tag = $DOCKUR_SNAPSHOT_TAG (default win11-snapshot-v1)
#   https://...    direct archive URL (.tar.zst/.tar.gz/.tgz/.7z/.zip, or the
#                  same + .enc suffix for the encrypted form)
# Empty = fresh install, nothing to do.
set -euo pipefail

log() { printf '[%s UTC] [snapshot] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

# Defaults so length checks are safe under set -u (note: ${#VAR:-} is a
# bad substitution in bash; default first, then measure).
RDP_PASSWORD="${RDP_PASSWORD:-}"
SNAPSHOT_KEY="${SNAPSHOT_KEY:-}"

SNAPSHOT="${DOCKUR_SNAPSHOT:-}"
[ -n "$SNAPSHOT" ] || { log "No snapshot requested; fresh install."; exit 0; }

STORAGE="$GITHUB_WORKSPACE/win11-storage"
mkdir -p "$STORAGE"
WORK="$GITHUB_WORKSPACE/.snapshot"
mkdir -p "$WORK"

if ! command -v zstd >/dev/null 2>&1; then
  log "Installing zstd..."
  sudo apt-get update -qq && sudo apt-get install -y -qq zstd
fi

# jq parses every release lookup below; install it if the runner lacks it.
if ! command -v jq >/dev/null 2>&1; then
  log "Installing jq..."
  sudo apt-get update -qq && sudo apt-get install -y -qq jq
fi

# Refuse to extract over an existing disk inside the same run.
if compgen -G "$STORAGE/*.img" >/dev/null || compgen -G "$STORAGE/*.qcow2" >/dev/null; then
  log "Storage already contains a disk image; keeping it."
  exit 0
fi

extract_archive() {
  local archive="$1"
  log "Extracting $archive -> win11-storage/"
  case "$archive" in
    *.zip)
      command -v unzip >/dev/null 2>&1 || { sudo apt-get install -y -qq unzip; }
      unzip -o -q "$archive" -d "$STORAGE"
      ;;
    *.7z)
      command -v 7z >/dev/null 2>&1 || { sudo apt-get install -y -qq p7zip-full; }
      7z x -y -o"$STORAGE" "$archive" >/dev/null
      ;;
    *.tar.gz|*.tgz)
      tar -xzpf "$archive" -C "$STORAGE" --no-same-owner
      ;;
    *.tar.zst)
      tar --zstd -xpf "$archive" -C "$STORAGE" --no-same-owner
      ;;
    *.tar)
      tar -xpf "$archive" -C "$STORAGE" --no-same-owner
      ;;
    *)
      # Unknown extension: let tar auto-detect compression. Inputs here are
      # the assembled release file (always names win11-storage.tar.zst).
      tar -xpf "$archive" -C "$STORAGE" --no-same-owner
      ;;
  esac
}

# Decrypt an AES-256-CBC snapshot: SNAPSHOT_KEY first, then the legacy
# RDP_PASSWORD-derived key used by captures before SNAPSHOT_KEY existed.
decrypt_archive() {
  local src_file="$1" dst_file="$2"
  if [ -n "${SNAPSHOT_KEY:-}" ]; then
    if openssl enc -d -aes-256-cbc -salt -pbkdf2 -iter 200000 -pass env:SNAPSHOT_KEY \
        -in "$src_file" -out "$dst_file" 2>/dev/null; then
      return 0
    fi
    log "Decrypt with SNAPSHOT_KEY failed; trying legacy RDP_PASSWORD..."
    rm -f "$dst_file"
  fi
  openssl enc -d -aes-256-cbc -salt -pbkdf2 -iter 200000 -pass env:RDP_PASSWORD \
    -in "$src_file" -out "$dst_file"
}

case "$SNAPSHOT" in
  auto|release|release:*)
    : "${GITHUB_TOKEN:?GITHUB_TOKEN is required to download a release snapshot}"
    : "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required to download a release snapshot}"
    if [ "$SNAPSHOT" = "auto" ]; then
      log "Auto snapshot: looking for the latest snapshot release in $GITHUB_REPOSITORY..."
      CANDIDATES="$(curl -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" \
        -H "Accept: application/vnd.github+json" \
        "https://api.github.com/repos/${GITHUB_REPOSITORY}/releases?per_page=100" 2>/dev/null || true)"
      if [ -z "$CANDIDATES" ]; then
        log "Could not list releases; starting fresh install."
        exit 0
      fi
      # API returns newest-first; take the first release carrying snapshot assets.
      REL_JSON="$(printf '%s' "$CANDIDATES" | jq -c '
        [.[] | select([.assets[].name
          | test("^win11-storage\\.tar\\.zst(\\.enc)?(\\.part-[0-9]+)?$")] | any)]
        | first // empty')"
      if [ -z "$REL_JSON" ] || [ "$REL_JSON" = "null" ]; then
        log "No snapshot release found; starting fresh install."
        exit 0
      fi
      TAG="$(printf '%s' "$REL_JSON" | jq -r .tag_name)"
      log "Using latest snapshot release: $TAG"
    else
      TAG="${SNAPSHOT#release:}"
      [ "$TAG" = "$SNAPSHOT" ] && TAG="${DOCKUR_SNAPSHOT_TAG:-win11-snapshot-v1}"
      [ -n "$TAG" ] || TAG="win11-snapshot-v1"
      log "Fetching snapshot release '$TAG' from $GITHUB_REPOSITORY..."
      REL_JSON="$(curl -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" \
        -H "Accept: application/vnd.github+json" \
        "https://api.github.com/repos/${GITHUB_REPOSITORY}/releases/tags/${TAG}")"
    fi

    # Downloads+assembles+verifies one asset family. Returns 1 when the
    # release has no assets matching $1 (so the caller can try the next).
    download_assets() {
      local regex="$1" outname="$2" sha_name="$3"
      local names=() name url
      mapfile -t names < <(printf '%s' "$REL_JSON" | jq -r '.assets[].name' \
        | grep -E "$regex" | sort || true)
      [ "${#names[@]}" -gt 0 ] || return 1
      : >"$WORK/$outname"
      for name in "${names[@]}"; do
        url="$(printf '%s' "$REL_JSON" | jq -r --arg n "$name" \
          '.assets[] | select(.name==$n) | .browser_download_url')"
        log "Downloading $name..."
        curl -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" -o "$WORK/$name" "$url" || return 1
        cat "$WORK/$name" >>"$WORK/$outname" || return 1
      done
      if printf '%s' "$REL_JSON" | jq -e --arg n "$sha_name" '.assets[] | select(.name==$n)' >/dev/null; then
        curl -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" -o "$WORK/$sha_name" \
          "$(printf '%s' "$REL_JSON" | jq -r --arg n "$sha_name" \
            '.assets[] | select(.name==$n) | .browser_download_url')" || return 1
        (cd "$WORK" && sha256sum -c "$sha_name") || return 1
        log "Checksum OK ($sha_name)."
      fi
      return 0
    }

    if download_assets '^win11-storage\.tar\.zst\.enc(\.part-[0-9]+)?$' \
        'win11-storage.tar.zst.enc' 'win11-storage.tar.zst.enc.sha256'; then
      [ -n "${SNAPSHOT_KEY:-}" ] || [ "${#RDP_PASSWORD}" -ge 8 ] \
        || { log "ERROR: encrypted snapshot requires the SNAPSHOT_KEY secret, or the legacy RDP_PASSWORD secret (>=8 chars), to decrypt."; exit 1; }
      log "Decrypting snapshot (AES-256-CBC, PBKDF2 200k; SNAPSHOT_KEY with legacy RDP_PASSWORD fallback)..."
      decrypt_archive "$WORK/win11-storage.tar.zst.enc" "$WORK/win11-storage.tar.zst"
      extract_archive "$WORK/win11-storage.tar.zst"
    elif download_assets '^win11-storage\.tar\.zst(\.part-[0-9]+)?$' \
        'win11-storage.tar.zst' 'win11-storage.tar.zst.sha256'; then
      log "Restoring legacy UNENCRYPTED snapshot (captured before encryption was added)."
      extract_archive "$WORK/win11-storage.tar.zst"
    else
      log "ERROR: no win11-storage.tar.zst[.enc][.part-NN] assets on release $TAG."
      exit 1
    fi
    ;;

  http://*|https://*)
    log "Downloading snapshot archive from URL..."
    fname="$(basename "${SNAPSHOT%%\?*}")"
    [ -n "$fname" ] || fname="snapshot.archive"
    curl -fsSL "$SNAPSHOT" -o "$WORK/$fname"
    case "$fname" in
      *.enc)
        [ -n "${SNAPSHOT_KEY:-}" ] || [ "${#RDP_PASSWORD}" -ge 8 ] \
          || { log "ERROR: encrypted snapshot URL requires the SNAPSHOT_KEY secret, or the legacy RDP_PASSWORD secret (>=8 chars)."; exit 1; }
        plain="${fname%.enc}"
        decrypt_archive "$WORK/$fname" "$WORK/$plain"
        extract_archive "$WORK/$plain"
        ;;
      *)
        extract_archive "$WORK/$fname"
        ;;
    esac
    ;;

  *)
    log "ERROR: unsupported DOCKUR_SNAPSHOT='$SNAPSHOT' (use release[:tag] or an https:// URL)."
    exit 1
    ;;
esac

if ! compgen -G "$STORAGE/*.img" >/dev/null && ! compgen -G "$STORAGE/*.qcow2" >/dev/null; then
  log "ERROR: restored snapshot contains no disk image (*.img/*.qcow2). Top level:"
  ls -la "$STORAGE" || true
  exit 1
fi

log "Snapshot restored into win11-storage. Dockur will boot the existing disk."
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  echo "- Snapshot restored: $SNAPSHOT" >>"$GITHUB_STEP_SUMMARY"
fi
