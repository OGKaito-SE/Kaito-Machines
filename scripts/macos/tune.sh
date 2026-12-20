#!/usr/bin/env bash
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

LEVEL="${1:-light}"
case "$LEVEL" in off | light | max) ;; *) kaito_die "Unknown level '$LEVEL' (off|light|max)." "Level '$LEVEL' tidak dikenal (off|light|max)." ;; esac
[ "$LEVEL" = off ] && exit 0
DRY="${KAITO_DRY_RUN:-0}"
user="${KAITO_USERNAME:-runner}"
APPLIED=0

apply() {
  local en=$1 id=$2
  shift 2
  if [ "$DRY" = 1 ]; then printf '  [dry-run] %s: %s\n' "$(msg "$en" "$id")" "$*"; APPLIED=$((APPLIED + 1)); return 0; fi
  if "$@" >/dev/null 2>&1; then
    printf '  + %s\n' "$(msg "$en" "$id")"; APPLIED=$((APPLIED + 1))
  else
    printf '  ! %s (%s)\n' "$(msg "$en" "$id")" "$(msg 'not applied' 'tidak diterapkan')"
  fi
}

printf '\n  KAITO Tune (macOS) - %s\n' "$LEVEL"
uid="$(id -u "$user" 2>/dev/null || echo 501)"

apply "Never sleep" "Tidak pernah sleep" sudo pmset -a sleep 0 displaysleep 0 disksleep 0
apply "Spotlight indexing off" "Indexing Spotlight dimatikan" sudo mdutil -a -i off
apply "Time Machine off" "Time Machine dimatikan" sudo tmutil disable
apply "Automatic software updates off" "Update software otomatis dimatikan" sudo softwareupdate --schedule off
apply "Reduce motion" "Kurangi gerakan" sudo -u "$user" defaults write com.apple.universalaccess reduceMotion -bool true
apply "Reduce transparency" "Kurangi transparansi" sudo -u "$user" defaults write com.apple.universalaccess reduceTransparency -bool true
apply "No window animations" "Tanpa animasi jendela" sudo -u "$user" defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool false
apply "No Dock launch animation" "Tanpa animasi peluncuran Dock" sudo -u "$user" defaults write com.apple.dock launchanim -bool false
apply "No crash-reporter dialogs" "Tanpa dialog crash reporter" sudo defaults write com.apple.CrashReporter DialogType none
apply "Photo analysis agent off" "Agen analisis foto dimatikan" sudo launchctl disable "gui/$uid/com.apple.photoanalysisd"
apply "Media analysis agent off" "Agen analisis media dimatikan" sudo launchctl disable "gui/$uid/com.apple.mediaanalysisd"

if [ "$LEVEL" = max ]; then
  apply "Analytics daemon off" "Daemon analytics dimatikan" sudo launchctl disable system/com.apple.analyticsd
fi

printf '\n  %s: %s\n' "$(msg 'Applied' 'Diterapkan')" "$APPLIED"
exit 0
