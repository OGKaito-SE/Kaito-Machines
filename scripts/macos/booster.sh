#!/usr/bin/env bash
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

MODE="${1:-safe}"
case "$MODE" in safe | deep | max) ;; *) kaito_die "Unknown mode '$MODE' (safe|deep|max)." "Mode '$MODE' tidak dikenal (safe|deep|max)." ;; esac
DRY="${KAITO_DRY_RUN:-0}"
CATALOG="${KAITO_CATALOG:-$HERE/macos-catalog.conf}"
KEEP=",$(kaito_lower "${KAITO_KEEP:-chrome,xcode}" | tr -d ' '),"
LIMIT="${KAITO_BOOST_MAX_MINUTES:-20}"
case "$LIMIT" in '' | *[!0-9]*) LIMIT=20 ;; esac
START_TS="$(date +%s)"
DEADLINE=0
[ "$LIMIT" -gt 0 ] && DEADLINE=$((START_TS + LIMIT * 60))
MACOS_VERSION="macOS $(sw_vers -productVersion 2>/dev/null || echo unknown)"
mkdir -p /tmp/kaito

is_kept() { case "$KEEP" in *",$1,"*) return 0 ;; esac; return 1; }
past_deadline() { [ "$DEADLINE" -gt 0 ] && [ "$(date +%s)" -ge "$DEADLINE" ]; }
remaining() {
  local max=$1 left
  [ "$DEADLINE" -gt 0 ] || { printf '%s' "$max"; return; }
  left=$((DEADLINE - $(date +%s)))
  [ "$left" -lt 30 ] && left=30
  [ "$left" -gt "$max" ] && left=$max
  printf '%s' "$left"
}

run() {
  if [ "$DRY" = 1 ]; then printf '   [dry-run] %s\n' "$*"; else sudo "$@" >/dev/null 2>&1 || true; fi
}

delete_tree() {
  local path=$1 secs rest stripped
  stripped="${path%/}"
  case "$stripped" in
    /*) ;;
    *)
      printf '  ! refused unsafe delete path: %s\n' "$path"
      return 0
      ;;
  esac
  case "$stripped" in
    ""|"/"|"/Applications"|"/System"|"/System/"*|"/Library"|"/Library/Applications"|"/Library/Applications/"*|"/Library/Frameworks"|"/usr"|"/usr/local"|"/usr/bin"|"/usr/bin/"*|"/usr/sbin"|"/usr/sbin/"*|"/usr/lib"|"/usr/lib/"*|"/usr/libexec"|"/usr/libexec/"*|"/usr/include"|"/usr/include/"*|"/var"|"/var/"*|"/etc"|"/etc/"*|"/private"|"/bin"|"/bin/"*|"/sbin"|"/sbin/"*|"/dev"|"/dev/"*|"/Users"|"/home"|"/home/"*|"/opt"|"."|".."|"~"|"~/"*|*"/../"*|*"/.."|*\\*)
      printf '  ! refused unsafe delete path: %s\n' "$path"
      return 0
      ;;
  esac
  case "$stripped" in
    /Users/*/Desktop|/Users/*/Documents|/Users/*/Downloads|/Users/*/Pictures|/Users/*/Music|/Users/*/Movies)
      printf '  ! refused unsafe delete path: %s\n' "$path"
      return 0
      ;;
    /Users/*)
      rest="${stripped#/Users/}"
      case "$rest" in
        */*) ;;
        *)
          printf '  ! refused unsafe delete path: %s\n' "$path"
          return 0
          ;;
      esac
      ;;
  esac
  case "${stripped#/}" in
    */*) ;;
    *)
      printf '  ! refused unsafe delete path: %s\n' "$path"
      return 0
      ;;
  esac
  secs="$(remaining "${2:-900}")"
  { [ -e "$path" ] || [ -L "$path" ]; } || return 0
  if [ "$DRY" = 1 ]; then printf '   [dry-run] rm -rf %s\n' "$path"; return 0; fi
  if [ -d "$path" ] && [ ! -L "$path" ]; then
    kaito_bounded "$secs" sudo sh -c 'find "$1" -mindepth 1 -maxdepth 1 -print0 | xargs -0 -n 1 -P 8 rm -rf; rm -rf "$1"' sh "$path" >/dev/null 2>&1 || true
  else
    sudo rm -rf "$path" >/dev/null 2>&1 || true
  fi
}

clear_glob() {
  local p
  compgen -G "$1" 2>/dev/null | while IFS= read -r p; do delete_tree "$p" 600; done
}

RESULT_NAMES=()
RESULT_FREED=()
RESULT_SECS=()
SKIPPED=()

step() {
  local en=$1 id=$2 name before after freed t0 secs
  shift 2
  name="$(msg "$en" "$id")"
  if past_deadline; then
    SKIPPED+=("$name")
    printf '  - %s ... %s\n' "$name" "$(msg 'skipped (time limit)' 'dilewati (batas waktu)')"
    return 0
  fi
  before="$(kaito_free_bytes)"
  t0="$(date +%s)"
  printf '  * %s ...' "$name"
  "$@" >/dev/null 2>>/tmp/kaito/booster.err || true
  after="$(kaito_free_bytes)"
  freed=$((after - before))
  [ "$freed" -lt 0 ] && freed=0
  secs=$(($(date +%s) - t0))
  printf ' +%s  (%ss)\n' "$(kaito_human "$freed")" "$secs"
  RESULT_NAMES+=("$name")
  RESULT_FREED+=("$freed")
  RESULT_SECS+=("$secs")
}

do_caches() {
  clear_glob '/Users/*/Library/Caches/*'
  clear_glob '/Library/Caches/*'
}
do_logs() {
  clear_glob '/Users/*/Library/Logs/*'
  clear_glob '/Library/Logs/*'
  clear_glob '/private/var/log/*.gz'
  clear_glob '/private/var/log/*.bz2'
  clear_glob '/private/var/log/asl/*.asl'
}
do_tmp() {
  if [ "$DRY" = 1 ]; then printf '   [dry-run] clean /private/var/tmp\n'; return 0; fi
  sudo find /private/var/tmp -mindepth 1 -maxdepth 1 ! -name 'com.apple.*' ! -name 'kaito*' -exec rm -rf {} + >/dev/null 2>&1 || true
}
do_brew() {
  command -v brew >/dev/null 2>&1 || return 0
  if [ "$DRY" = 1 ]; then printf '   [dry-run] brew cleanup\n'; return 0; fi
  kaito_brew cleanup -s --prune=all >/dev/null 2>&1 || true
  delete_tree "$(brew --cache 2>/dev/null || echo /nonexistent)" 300
}
do_dev_caches() {
  clear_glob '/Users/*/.npm/_cacache'
  clear_glob '/Users/*/.gradle/caches'
  clear_glob '/Users/*/.cache/*'
  if [ "$DRY" != 1 ] && command -v pip3 >/dev/null 2>&1; then pip3 cache purge >/dev/null 2>&1 || true; fi
}
do_xcode_caches() {
  clear_glob '/Users/*/Library/Developer/Xcode/DerivedData'
  clear_glob '/Users/*/Library/Developer/Xcode/iOS DeviceSupport'
  clear_glob '/Users/*/Library/Developer/Xcode/watchOS DeviceSupport'
  clear_glob '/Users/*/Library/Developer/CoreSimulator/Caches'
}
do_trash() { clear_glob '/Users/*/.Trash/*'; }

do_snapshots() {
  local date
  tmutil listlocalsnapshots / 2>/dev/null | sed -n 's/^com\.apple\.TimeMachine\.\(.*\)\.local$/\1/p' | while IFS= read -r date; do
    run tmutil deletelocalsnapshots "$date"
  done
}
do_updates() { clear_glob '/Library/Updates/*'; }
do_sleepimage() {
  run pmset -a hibernatemode 0
  delete_tree /private/var/vm/sleepimage 60
}
do_reports() {
  clear_glob '/Library/Logs/DiagnosticReports/*'
  clear_glob '/Users/*/Library/Logs/DiagnosticReports/*'
}

do_simulators() {
  if [ "$DRY" != 1 ] && command -v xcrun >/dev/null 2>&1; then
    kaito_bounded "$(remaining 600)" xcrun simctl shutdown all >/dev/null 2>&1 || true
    kaito_bounded "$(remaining 600)" xcrun simctl delete all >/dev/null 2>&1 || true
    kaito_bounded "$(remaining 600)" xcrun simctl runtime delete all >/dev/null 2>&1 || true
  fi
  delete_tree /Library/Developer/CoreSimulator/Volumes 900
  delete_tree /Library/Developer/CoreSimulator/Images 900
  clear_glob '/Users/*/Library/Developer/CoreSimulator'
}

do_xcode_old() {
  local sel selapp selreal app real
  sel="$(xcode-select -p 2>/dev/null || true)"
  case "$sel" in *.app/*) ;; *) return 0 ;; esac
  selapp="${sel%%.app/*}.app"
  selreal="$(cd -P "$selapp" 2>/dev/null && pwd -P || printf '%s' "$selapp")"
  compgen -G '/Applications/Xcode*.app' | while IFS= read -r app; do
    [ -L "$app" ] && continue
    real="$(cd -P "$app" 2>/dev/null && pwd -P || printf '%s' "$app")"
    [ "$real" = "$selreal" ] && continue
    delete_tree "$app" 900
  done
  if [ "$DRY" != 1 ]; then
    compgen -G '/Applications/Xcode*.app' | while IFS= read -r app; do
      if [ -L "$app" ] && [ ! -e "$app" ]; then sudo rm -f "$app" >/dev/null 2>&1 || true; fi
    done
  fi
}

remove_entry() {
  local folders=$1 special=$2 f
  case "$special" in
    special:xcode-old) do_xcode_old ;;
    special:simulators) do_simulators ;;
  esac
  printf '%s\n' "$folders" | tr ';' '\n' | while IFS= read -r f; do
    f="$(printf '%s' "$f" | sed -e 's/^ *//' -e 's/ *$//')"
    [ -n "$f" ] && clear_glob "$f"
  done
}

entry_present() {
  local folders=$1 special=$2 f count found
  case "$special" in
    special:xcode-old) count="$(compgen -G '/Applications/Xcode*.app' 2>/dev/null | wc -l | tr -d ' ')"; [ "${count:-0}" -gt 1 ]; return ;;
    special:simulators) { [ -d /Library/Developer/CoreSimulator ] || compgen -G '/Users/*/Library/Developer/CoreSimulator' >/dev/null 2>&1; }; return ;;
  esac
  found="$(printf '%s\n' "$folders" | tr ';' '\n' | while IFS= read -r f; do
    f="$(printf '%s' "$f" | sed -e 's/^ *//' -e 's/ *$//')"
    if [ -n "$f" ] && compgen -G "$f" >/dev/null 2>&1; then echo yes; fi
  done)"
  case "$found" in *yes*) return 0 ;; esac
  return 1
}

do_catalog() {
  [ -r "$CATALOG" ] || { kaito_warn "Catalog not found: $CATALOG" "Katalog tidak ditemukan: $CATALOG"; return 0; }
  local line id name folders special
  while IFS= read -r line; do
    case "$line" in '' | '#'* | ' '*'#'*) continue ;; esac
    IFS='|' read -r id name folders special <<<"$line"
    id="$(printf '%s' "$id" | tr -d ' ')"
    [ -n "$id" ] || continue
    name="$(printf '%s' "$name" | sed -e 's/^ *//' -e 's/ *$//')"
    special="$(printf '%s' "$special" | tr -d ' ')"
    is_kept "$id" && continue
    entry_present "$folders" "$special" || continue
    step "Remove $name" "Hapus $name" remove_entry "$folders" "$special"
  done <"$CATALOG"
}

start_free="$(kaito_free_bytes)"
printf '\n  KAITO Storage Booster (macOS)\n  Mode: %s   %s: %s\n  %s   Keep: %s   %s: %s min\n\n' \
  "$MODE" "$(msg 'Free now' 'Kosong sekarang')" "$(kaito_human "$start_free")" "$MACOS_VERSION" "${KEEP//,/ }" \
  "$(msg 'Time limit' 'Batas waktu')" "$LIMIT"

step "Caches" "Cache" do_caches
step "Logs" "Log" do_logs
step "Temporary files" "File sementara" do_tmp
step "Homebrew cleanup" "Pembersihan Homebrew" do_brew
step "Developer caches (npm, Gradle, pip)" "Cache developer (npm, Gradle, pip)" do_dev_caches
step "Xcode DerivedData and device support" "Xcode DerivedData dan device support" do_xcode_caches
step "Trash" "Sampah" do_trash
if [ "$MODE" = deep ] || [ "$MODE" = max ]; then
  step "Time Machine local snapshots" "Snapshot lokal Time Machine" do_snapshots
  step "System update leftovers" "Sisa update sistem" do_updates
  step "Sleep image" "Sleep image" do_sleepimage
  step "Diagnostic reports" "Laporan diagnostik" do_reports
fi
[ "$MODE" = max ] && do_catalog

end_free="$(kaito_free_bytes)"
gained=$((end_free - start_free))
[ "$gained" -lt 0 ] && gained=0
line="$(msg 'Free space' 'Ruang kosong'): $(kaito_human "$start_free") -> $(kaito_human "$end_free") (+$(kaito_human "$gained"))"
printf '\n  %s\n\n' "$line"

rows=''
i=0
while [ "$i" -lt "${#RESULT_NAMES[@]}" ]; do
  if [ "${RESULT_FREED[$i]}" -gt 0 ]; then
    rows="${rows}| ${RESULT_NAMES[$i]} | $(kaito_human "${RESULT_FREED[$i]}") | ${RESULT_SECS[$i]}s |
"
  fi
  i=$((i + 1))
done
kaito_summary "

**${line}**

| Step | Freed | Time |
|---|---|---|
${rows}"
if [ "${#SKIPPED[@]}" -gt 0 ]; then
  kaito_summary "**Skipped because of the time limit (${LIMIT} min):** $(printf '%s, ' "${SKIPPED[@]}" | sed 's/, $//')"
  kaito_info "${#SKIPPED[@]} step(s) skipped because of the ${LIMIT}-minute time limit (raise boost_max_minutes)." "${#SKIPPED[@]} langkah dilewati karena batas waktu ${LIMIT} menit (naikkan boost_max_minutes)."
fi
exit 0
