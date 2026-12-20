#!/usr/bin/env bash
set -Eeuo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

KICKSTART="${KAITO_KICKSTART:-/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart}"
user="${KAITO_USERNAME:-runner}"
desktop="$(kaito_lower "${KAITO_DESKTOP:-true}")"
vnc_legacy="$(kaito_lower "${KAITO_VNC_LEGACY:-false}")"
password="$(kaito_secret MAC_PASSWORD)"
mkdir -p /tmp/kaito

[ -n "$password" ] || kaito_die \
  "MAC_PASSWORD is missing. Add it in Settings > Secrets and variables > Actions." \
  "MAC_PASSWORD belum diisi. Tambahkan di Settings > Secrets and variables > Actions."
[ "${#password}" -ge 8 ] || kaito_die "MAC_PASSWORD must be at least 8 characters." "MAC_PASSWORD minimal 8 karakter."
if ! printf '%s' "$user" | grep -Eq '^[a-z_][a-z0-9_-]{0,30}$'; then
  kaito_die \
    "Invalid username '$user' (lowercase letters, digits, _ or -, must start with a lowercase letter or _)." \
    "Username '$user' tidak valid (huruf kecil, angka, _ atau -, harus diawali huruf kecil atau _)."
fi
case "$user" in
  root|nobody|daemon|bin|sys|sync|games|man|lp|mail|www|_*)
    kaito_die \
      "Refusing to use reserved/system username '$user'." \
      "Menolak memakai nama pengguna sistem '$user'."
    ;;
esac
kaito_mask "$password"
if [ "$vnc_legacy" = true ]; then
  kaito_mask "${password:0:8}"
fi

create_user_dscl() {
  local uid last
  last="$(dscl . -list /Users UniqueID | awk '{ print $2 }' | sort -n | tail -n 1)"
  uid=$((last + 1))
  [ "$uid" -ge 501 ] || uid=501
  sudo dscl . -create "/Users/$user"
  sudo dscl . -create "/Users/$user" UserShell /bin/zsh
  sudo dscl . -create "/Users/$user" RealName "Kaito"
  sudo dscl . -create "/Users/$user" UniqueID "$uid"
  sudo dscl . -create "/Users/$user" PrimaryGroupID 20
  sudo dscl . -create "/Users/$user" NFSHomeDirectory "/Users/$user"
  sudo dscl . -passwd "/Users/$user" "$password"
  sudo createhomedir -c -u "$user" >/dev/null 2>&1 || { sudo mkdir -p "/Users/$user" && sudo chown "$user:staff" "/Users/$user"; }
}

if id -u "$user" >/dev/null 2>&1; then
  existing_uid="$(id -u "$user")"
  if [ "$existing_uid" -lt 500 ]; then
    kaito_die \
      "Refusing to reset the password of system account '$user' (uid $existing_uid)." \
      "Menolak mengatur ulang sandi akun sistem '$user' (uid $existing_uid)."
  fi
  sudo dscl . -passwd "/Users/$user" "$password" \
    || kaito_die "Could not set the password of '$user'." "Gagal mengatur password '$user'."
  kaito_info "User '$user' already exists - password updated" "User '$user' sudah ada - password diperbarui"
else
  if printf '%s\n%s\n' "$password" "$password" | sudo sysadminctl -addUser "$user" -fullName "Kaito" -interactive -admin 2>&1 | sudo tee /tmp/kaito/sysadminctl.log >/dev/null && id -u "$user" >/dev/null 2>&1; then
    kaito_info "User '$user' created" "User '$user' berhasil dibuat"
  else
    kaito_warn "sysadminctl could not create '$user' (see /tmp/kaito/sysadminctl.log) - trying dscl" "sysadminctl gagal membuat '$user' (lihat /tmp/kaito/sysadminctl.log) - mencoba dscl"
    create_user_dscl || kaito_die "Could not create the user '$user'." "Gagal membuat user '$user'."
    kaito_info "User '$user' created (dscl)" "User '$user' dibuat (dscl)"
  fi
fi
sudo dseditgroup -o edit -a "$user" -t user admin >/dev/null 2>&1 || kaito_warn "Could not add '$user' to the admin group" "Gagal menambahkan '$user' ke grup admin"
if dscl . -read /Groups/com.apple.access_ssh >/dev/null 2>&1; then
  sudo dseditgroup -o edit -a "$user" -t user com.apple.access_ssh >/dev/null 2>&1 || true
fi

if printf '%s\n' "$password" | dscl . -authonly "$user" >/dev/null 2>&1; then
  kaito_info "Password check for '$user': OK" "Pemeriksaan password '$user': OK"
else
  kaito_warn "Password check for '$user' FAILED - the account may reject logins" "Pemeriksaan password '$user' GAGAL - akun mungkin menolak login"
fi

sudo systemsetup -setremotelogin on 2>&1 | sudo tee /tmp/kaito/systemsetup.log >/dev/null || true
if ! kaito_port_open 22; then
  sudo launchctl enable system/com.openssh.sshd >/dev/null 2>&1 || true
  sudo launchctl bootstrap system /System/Library/LaunchDaemons/ssh.plist >/dev/null 2>&1 \
    || sudo launchctl load -w /System/Library/LaunchDaemons/ssh.plist >/dev/null 2>&1 || true
fi
if kaito_wait_port 22 20; then
  kaito_info "SSH (Remote Login) is listening on port 22" "SSH (Remote Login) mendengarkan di port 22"
else
  kaito_die \
    "SSH is not listening on port 22 (see /tmp/kaito/systemsetup.log). On your own Mac enable System Settings > General > Sharing > Remote Login." \
    "SSH tidak mendengarkan di port 22 (lihat /tmp/kaito/systemsetup.log). Di Mac Anda sendiri aktifkan System Settings > General > Sharing > Remote Login."
fi

if [ -n "${AUTHORIZED_KEYS:-}" ]; then
  home="$(dscl . -read "/Users/$user" NFSHomeDirectory 2>/dev/null | awk '{ print $2 }')"
  home="${home:-/Users/$user}"
  sudo mkdir -p "$home/.ssh"
  printf '%s\n' "$AUTHORIZED_KEYS" | sudo tee "$home/.ssh/authorized_keys" >/dev/null
  sudo chmod 700 "$home/.ssh"
  sudo chmod 600 "$home/.ssh/authorized_keys"
  sudo chown -R "$user" "$home/.ssh" 2>/dev/null || true
  kaito_info "Authorized keys set for '$user'" "Authorized keys untuk '$user' diatur"
fi

if [ "$desktop" = true ]; then
  if [ -x "$KICKSTART" ]; then
    sudo "$KICKSTART" -activate -configure -access -on -privs -all -restart -agent 2>&1 | sudo tee /tmp/kaito/kickstart.log >/dev/null || true
    sudo "$KICKSTART" -configure -allowAccessFor -users "$user" 2>&1 | sudo tee -a /tmp/kaito/kickstart.log >/dev/null || true
    sudo "$KICKSTART" -configure -clientopts -setmenuextra -menuextra yes 2>&1 | sudo tee -a /tmp/kaito/kickstart.log >/dev/null || true
    if [ "$vnc_legacy" = true ]; then
      sudo "$KICKSTART" -configure -clientopts -setvnclegacy -vnclegacy yes -clientopts -setvncpw -vncpw "${password:0:8}" 2>&1 | sudo tee -a /tmp/kaito/kickstart.log >/dev/null || true
      kaito_info "Legacy VNC password enabled (first 8 characters of MAC_PASSWORD)" "Password VNC legacy aktif (8 karakter pertama MAC_PASSWORD)"
    fi
  fi
  if ! kaito_port_open 5900; then
    sudo launchctl enable system/com.apple.screensharing >/dev/null 2>&1 || true
    sudo launchctl load -w /System/Library/LaunchDaemons/com.apple.screensharing.plist >/dev/null 2>&1 || true
  fi
  if kaito_wait_port 5900 20; then
    kaito_info "Screen Sharing (VNC) is listening on port 5900" "Screen Sharing (VNC) mendengarkan di port 5900"
  else
    kaito_warn \
      "Screen Sharing did not start (see /tmp/kaito/kickstart.log). macOS may need approval in System Settings; SSH still works." \
      "Screen Sharing tidak berjalan (lihat /tmp/kaito/kickstart.log). macOS mungkin butuh persetujuan di System Settings; SSH tetap berfungsi."
  fi
fi

sudo pmset -a sleep 0 displaysleep 0 disksleep 0 >/dev/null 2>&1 || true

kaito_info "Access is ready for '$user'" "Akses siap untuk '$user'"
