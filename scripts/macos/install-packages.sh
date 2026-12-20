#!/usr/bin/env bash
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

list="$(printf '%s' "${KZ_PACKAGES:-}" | tr ', ' '\n\n' | grep -v '^$' || true)"
if [ -z "$list" ]; then
  kz_info "No extra packages requested" "Tidak ada paket tambahan"
  exit 0
fi
command -v brew >/dev/null 2>&1 || kz_die "Homebrew is not installed." "Homebrew belum terpasang."

printf '%s\n' "$list" | while IFS= read -r pkg; do
  kind=formula
  name=$pkg
  case "$pkg" in cask:*) kind=cask; name="${pkg#cask:}" ;; esac
  if ! printf '%s' "$name" | grep -Eq '^[a-z0-9][a-z0-9@._+-]*$'; then
    kz_warn "Skipping invalid package name '$pkg'" "Melewati nama paket tidak valid '$pkg'"
    continue
  fi
  kz_info "Installing $pkg ..." "Memasang $pkg ..."
  if [ "$kind" = cask ]; then
    kz_brew install --cask "$name" >/dev/null 2>&1 || kz_warn "Package $pkg failed" "Paket $pkg gagal"
  else
    kz_brew install "$name" >/dev/null 2>&1 || kz_warn "Package $pkg failed" "Paket $pkg gagal"
  fi
done
exit 0
