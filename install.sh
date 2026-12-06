#!/usr/bin/env bash
# Symlink the scripts into ~/.local/bin and set up ~/.config/browser-locked/config.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/browser-locked-lib.sh"

gocryptfs_install_hint() {
  local id="" id_like=""
  [[ -r /etc/os-release ]] && id=$(. /etc/os-release; echo "${ID:-}") && id_like=$(. /etc/os-release; echo "${ID_LIKE:-}")
  case " $id $id_like " in
    *" arch "*)                 echo "sudo pacman -S gocryptfs" ;;
    *" debian "*|*" ubuntu "*)  echo "sudo apt install gocryptfs" ;;
    *" fedora "*|*" rhel "*)    echo "sudo dnf install gocryptfs" ;;
    *" suse "*|*" opensuse "*)  echo "sudo zypper install gocryptfs" ;;
    *" nixos "*)                echo "add gocryptfs to environment.systemPackages" ;;
    *)                          echo "install gocryptfs with your package manager" ;;
  esac
}

# Dependencies
command -v gocryptfs >/dev/null || echo "note: gocryptfs isn't installed ($(gocryptfs_install_hint))"
command -v fusermount3 >/dev/null || command -v fusermount >/dev/null ||
  echo "note: no fusermount3/fusermount found; install your distro's fuse3 package"
command -v kdialog >/dev/null || command -v zenity >/dev/null ||
  echo "note: neither kdialog nor zenity is installed; the password prompt needs one of them"

# Scripts
mkdir -p "$HOME/.local/bin"
for s in browser-locked browser-vault-new; do
  chmod +x "$here/$s"
  ln -sfn "$here/$s" "$HOME/.local/bin/$s"
  echo "linked ~/.local/bin/$s"
done

# Config
if [[ ! -f "$conf" ]]; then
  mkdir -p "$(dirname "$conf")"
  cat > "$conf" <<'CONF'
# browser-locked settings: "key = value" lines; lines starting with # are ignored.

# Where the vaults live: <vault_dir>/<browser>/<Profile>.vault
vault_dir = ~/.local/share/browser-locked

# Extra flags passed to the browser on every launch, separated by spaces.
browser_flags =

# The command for a browser, when it isn't the same as the name you pass:
# chromium.command = chromium-browser
# chromium.command = flatpak run org.chromium.Chromium

# Extra flags for one browser only, added after browser_flags:
# chromium.flags = --force-device-scale-factor=1.1

# Password prompt: auto, kdialog, zenity or tty
# dialog = auto

# password_tries = 3        # wrong passwords allowed per launch
# lock_check_interval = 2   # seconds between "is the profile still open?" checks
# lock_idle_checks = 3      # checks in a row with nothing using it before locking
# unmount_tries = 15        # attempts (1 s apart) to lock before giving up
CONF
  echo "created $conf"
fi

if [[ -t 0 ]]; then
  echo
  echo "Extra browser flags for every profile (e.g. --enable-features=VaapiVideoDecoder)."
  read -rei "$(conf_get browser_flags)" -p "Flags, blank for none: " flags
  conf_set browser_flags "$flags"
  echo "saved to $conf"
fi
