# Shared helpers for browser-locked, browser-vault-new and install.sh. Sourced, not run.

conf="${XDG_CONFIG_HOME:-$HOME/.config}/browser-locked/config"
ui=tty   # set with pick_ui; browser-vault-new and install.sh stay in the terminal

# conf_get <key> [default]: the value of the last "key = value" line for <key> in the
# config. Surrounding quotes are dropped. A missing or empty value gives <default>.
conf_get() {
  local v=""
  [[ -f "$conf" ]] && v=$(awk -v k="$1" '
    /^[[:space:]]*(#|$)/ { next }
    { i = index($0, "="); if (!i) next
      key = substr($0, 1, i - 1); gsub(/^[[:space:]]+|[[:space:]]+$/, "", key)
      if (key == k) { val = substr($0, i + 1); gsub(/^[[:space:]]+|[[:space:]]+$/, "", val); found = 1 } }
    END { if (found) print val }' "$conf")
  if (( ${#v} >= 2 )) && [[ "$v" == \"*\" || "$v" == \'*\' ]]; then v=${v:1:${#v}-2}; fi
  printf '%s' "${v:-${2-}}"
}

# conf_set <key> <value>: replace the key's line in the config, or append one.
conf_set() {
  mkdir -p "$(dirname "$conf")"; touch "$conf"
  local tmp; tmp=$(mktemp "$conf.XXXXXX")
  awk -v k="$1" -v line="$1 = $2" '
    !done && /^[[:space:]]*[^#]/ { i = index($0, "=")
      if (i) { key = substr($0, 1, i - 1); gsub(/^[[:space:]]+|[[:space:]]+$/, "", key)
               if (key == k) { print line; done = 1; next } } }
    { print }
    END { if (!done) print line }' "$conf" > "$tmp" && mv "$tmp" "$conf"
}

# conf_int <var> <key> <default>: set <var> to the key's value, which must be a whole number.
conf_int() {
  local v; v=$(conf_get "$2" "$3")
  [[ "$v" =~ ^[0-9]+$ ]] || die "\"$2\" must be a whole number in $conf (got \"$v\")."
  printf -v "$1" '%s' "$v"
}

expand_path() { if [[ "$1" == "~" || "$1" == "~/"* ]]; then printf '%s' "$HOME${1:1}"; else printf '%s' "$1"; fi; }

# --- dialogs: kdialog (KDE/Qt), zenity (GNOME/GTK), or the terminal -------------------

# pick_ui: set $ui from the "dialog" setting (auto, kdialog, zenity or tty).
pick_ui() {
  local want order; want=$(conf_get dialog auto)
  case "$want" in
    kdialog|zenity) command -v "$want" >/dev/null && { ui=$want; return; } ;;
    tty) ui=tty; return ;;
    auto) ;;
    *) ui=tty; die "\"dialog\" in $conf must be auto, kdialog, zenity or tty (got \"$want\")." ;;
  esac
  # auto: prefer the dialog that matches the desktop, then whichever is installed
  if [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]]; then order="kdialog zenity"; else order="zenity kdialog"; fi
  for ui in $order; do command -v "$ui" >/dev/null && return; done
  ui=tty
}

# ui_password <title> <text>: print the entered password; fail if cancelled.
ui_password() {
  case "$ui" in
    kdialog) kdialog --title "$1" --password "$2" ;;
    zenity)  zenity --entry --hide-text --title "$1" --text "$2" ;;
    *) local pw; { read -rsp "$2 " pw && echo; } </dev/tty >/dev/tty 2>&1 || return 1; printf '%s\n' "$pw" ;;
  esac
}

# ui_msg <error|warning> <title> <text>
ui_msg() {
  case "$ui" in
    kdialog) if [[ "$1" == error ]]; then kdialog --title "$2" --error "$3"; else kdialog --title "$2" --sorry "$3"; fi ;;
    zenity)  zenity "--$1" --no-markup --title "$2" --text "$3" ;;
    *) printf '%s: %s\n' "$2" "$3" >&2
       # launched without a terminal (e.g. from a .desktop file): try a notification instead
       [[ -t 2 ]] || { command -v notify-send >/dev/null && notify-send "$2" "$3"; } ;;
  esac
}
ui_error() { ui_msg error "${dlg:-browser-locked}" "$1"; }
ui_warn()  { ui_msg warning "${dlg:-browser-locked}" "$1"; }
die() { ui_error "$1"; exit 1; }

# --- settings ---------------------------------------------------------------------------

# load_settings <browser>: set key, vault_dir, browser_cmd, browser_flags and the timings.
load_settings() {
  [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]] || die "Invalid browser name: $1"
  key=${1,,}
  vault_dir=$(expand_path "$(conf_get vault_dir "~/.local/share/browser-locked")")
  read -ra browser_cmd   <<< "$(conf_get "$key.command" "$key")"
  # Global flags first, then the browser's own, so a browser can override a global flag.
  read -ra browser_flags <<< "$(conf_get browser_flags) $(conf_get "$key.flags")"
  conf_int password_tries      password_tries 3
  conf_int lock_check_interval lock_check_interval 2
  conf_int lock_idle_checks    lock_idle_checks 3
  conf_int unmount_tries       unmount_tries 15
}

check_profile_name() {
  [[ -n "$1" && "$1" != */* && "$1" != .* ]] || die "Invalid profile name: $1"
}

# fuse_unmount <dir>: FUSE 3 systems may only have fusermount3; older ones only fusermount.
fuse_unmount() {
  if command -v fusermount3 >/dev/null; then fusermount3 -u "$1"; else fusermount -u "$1"; fi
}
