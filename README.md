# browser-locked

Password-protect Chromium-based browser profiles that are run with `--user-data-dir`.
Each profile lives in a [gocryptfs](https://nuetzlich.net/gocryptfs/) vault that is
unlocked only while the browser is open.

## Install

Install gocryptfs:

| Distro | Command |
| --- | --- |
| Arch, Manjaro, CachyOS | `sudo pacman -S gocryptfs` |
| Debian, Ubuntu, Mint | `sudo apt install gocryptfs` |
| Fedora | `sudo dnf install gocryptfs` |
| openSUSE | `sudo zypper install gocryptfs` |
| NixOS | add `gocryptfs` to `environment.systemPackages` |

You also need FUSE (`fuse3`, usually already installed) and `kdialog` or `zenity` for the
password prompt. Then:

```bash
git clone https://github.com/Brunight/browser-locked.git
cd browser-locked
./install.sh
```

Keep the cloned folder: the installed commands are symlinks into it, so `git pull` updates them.

It symlinks the scripts into `~/.local/bin`, creates the config if there isn't one, and asks
for extra browser flags to use on every launch.

## Use

`<browser>` is the browser's name, e.g. `chromium`. It's also the command that's run, unless
the config sets `<browser>.command`.

```bash
browser-vault-new chromium Work   # create a vault (moves an existing profile in, if any)
browser-locked chromium Work      # ask for the password, unlock, launch, lock on exit
```

`browser-vault-new` asks whether to create a launcher (`Y/n`). It writes
`~/.local/share/applications/browser-locked-<browser>-<Name>.desktop` with the browser's icon,
and leaves an existing file alone. To use your own `.desktop` entry instead, point it at
the launcher:

```ini
Exec=/home/you/.local/bin/browser-locked chromium Work %U
StartupWMClass=chromium_Work
```

## Config

`~/.config/browser-locked/config` (or under `$XDG_CONFIG_HOME`), as `key = value` lines.
Everything is optional.

| Key | Default | What it does |
| --- | --- | --- |
| `vault_dir` | `~/.local/share/browser-locked` | Vaults go in `<vault_dir>/<browser, lowercased>/<Name>.vault` |
| `browser_flags` | none | Extra flags for every launch, separated by spaces |
| `<browser>.flags` | none | Extra flags for that browser only, added after `browser_flags`, e.g. `chromium.flags = --force-device-scale-factor=1.1` |
| `<browser>.command` | `<browser>` | Command to run, e.g. `chromium.command = flatpak run org.chromium.Chromium` |
| `dialog` | `auto` | Password prompt: `auto`, `kdialog`, `zenity` or `tty` |
| `password_tries` | `3` | Wrong passwords allowed per launch |
| `lock_check_interval` | `2` | Seconds between checks for whether the profile is still open |
| `lock_idle_checks` | `3` | Checks in a row with nothing using the profile before it's locked |
| `unmount_tries` | `15` | Attempts (1 s apart) to lock before giving up |

`dialog = auto` uses `kdialog` on KDE and `zenity` elsewhere (GNOME, Hyprland, Sway, ...),
whichever is installed, and falls back to the terminal.

## Layout

| What | Where |
| --- | --- |
| Encrypted vault | `<vault_dir>/<browser>/<Name>.vault` |
| Unlocked profile (while open) | `$XDG_RUNTIME_DIR/<browser>-<Name>` |
| Recovery key after `browser-vault-new` | `$XDG_RUNTIME_DIR/<browser>-<Name>-RECOVERY-KEY.txt` (RAM only) |

## How it behaves

- Wrong passwords are retried; other unlock errors are shown as-is.
- Only the launch that unlocked the vault locks it again, after nothing has used the
  profile for a few seconds. Browser restarts (applying flags, updates) keep it unlocked.
- The mountpoint is read-only (`0500`) while locked, so a browser started without the vault
  unlocked fails instead of writing an unencrypted profile there. It's made writable only for
  the mount itself, since `fusermount` needs that.
- Turn off "Continue running background apps" in each locked profile, or it can't lock.

## Change the password

```bash
gocryptfs -passwd <vault_dir>/<browser>/<Name>.vault
```

## License

[MIT](LICENSE)
