# kde-wallpaper-sync

KDE doesn't sync your desktop wallpaper to the lockscreen or login screen when you change it. This fixes that.

Change your wallpaper normally (right-click desktop → Configure Desktop and Wallpaper) and it automatically updates everywhere.

## Requirements

- KDE Plasma 6
- SDDM or plasmalogin as the login manager
- `qt6-tools` (for `qdbus6`)
- `inotify-tools` (installed automatically if missing)

## Install

```bash
git clone https://github.com/morriscode/kde-wallpaper-sync.git
cd kde-wallpaper-sync
./install.sh
```

The installer will:
- Install `inotify-tools` if not present (supports pacman, apt, dnf)
- Detect your login manager (SDDM or plasmalogin) and, for SDDM, the active theme
- Install a background watcher as a systemd user service
- Set up a passwordless sudo rule scoped to only the login screen helper

## Security

The login screen's settings live outside your home, so updating them needs root. The installer adds one sudoers rule
that lets your user run only the helper for your login manager (`/usr/local/bin/sddm-set-background` or
`/usr/local/bin/plasmalogin-set-wallpaper`) without a password. Because the helper runs as root, it treats its
argument as untrusted:

- **SDDM:** the path must resolve to an existing image under `/home`, `/usr/share/wallpapers` or
  `/usr/share/backgrounds`, may not contain control characters or backslashes, and is written to `theme.conf` as
  plain text (no `sed`, no shell).
- **plasmalogin:** the login screen can't read your home folder, so the image is copied to a root-owned folder,
  `/usr/local/share/plasmalogin-wallpaper`. Copying as root is the risky part: a careless helper could be asked to
  copy `/etc/shadow` somewhere world-readable. So the file is opened first and checked through that open descriptor,
  which means a symlink can't be swapped in between the check and the copy. It must be a real image, either owned by
  you under `/home` or in a system wallpaper folder. The copy never goes into `/var/lib/plasmalogin`, because that
  folder is owned by the plasmalogin user, which could plant symlinks there for root to write through.

Uninstalling removes the rule and the helper.

Found a problem? Open an issue.

## Uninstall

```bash
./uninstall.sh
```

## How it works

A systemd user service runs a watcher script that uses `inotifywait` to monitor `~/.config/plasma-org.kde.plasma.desktop-appletsrc` for changes. When it changes, the watcher asks plasmashell over D-Bus for the current wallpaper (the config file can hold stale entries from old desktops), then:

1. Updates the lockscreen config via `kwriteconfig6`
2. Updates the login screen via a root helper: the SDDM theme's `background=`, or plasmalogin's `/etc/plasmalogin.conf`

**Why `inotifywait` on the directory instead of the file?**
KDE writes config files atomically — it writes to a temp file then renames it into place. Watching the file directly with `close_write` never fires. Watching the parent directory for `moved_to` catches the rename.

## Limitations

- Multi-monitor setups with different wallpapers per screen: only the first wallpaper found is synced to the lockscreen and login screen
- SDDM themes that don't use a `background=` key in `theme.conf` may not be supported

## License

MIT, see [LICENSE](LICENSE).
