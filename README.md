# kde-wallpaper-sync

KDE doesn't sync your desktop wallpaper to the lockscreen or SDDM login screen when you change it. This fixes that.

Change your wallpaper normally (right-click desktop → Configure Desktop and Wallpaper) and it automatically updates everywhere.

## Requirements

- KDE Plasma 6
- SDDM as the display manager
- `inotify-tools` (installed automatically if missing)

## Install

```bash
git clone https://github.com/morriscode/kde-wallpaper-sync.git
cd kde-wallpaper-sync
./install.sh
```

The installer will:
- Install `inotify-tools` if not present (supports pacman, apt, dnf)
- Detect your active SDDM theme automatically
- Install a background watcher as a systemd user service
- Set up a passwordless sudo rule scoped to only the SDDM update helper

## Security

The SDDM theme lives in `/usr/share`, so updating it needs root. The installer adds one sudoers rule that lets your
user run only `/usr/local/bin/sddm-set-background` without a password. Because that helper runs as root, it treats
its argument as untrusted: the path must resolve to an existing image under `/home`, `/usr/share/wallpapers` or
`/usr/share/backgrounds`, may not contain control characters or backslashes, and is written to `theme.conf` as plain
text (no `sed`, no shell). Uninstalling removes the rule.

Found a problem? Open an issue.

## Uninstall

```bash
./uninstall.sh
```

## How it works

A systemd user service runs a watcher script that uses `inotifywait` to monitor `~/.config/plasma-org.kde.plasma.desktop-appletsrc` for changes. When KDE writes a new wallpaper selection, the watcher:

1. Updates the lockscreen config via `kwriteconfig6`
2. Updates the SDDM theme's `background=` via a root helper script

**Why `inotifywait` on the directory instead of the file?**
KDE writes config files atomically — it writes to a temp file then renames it into place. Watching the file directly with `close_write` never fires. Watching the parent directory for `moved_to` catches the rename.

## Limitations

- Multi-monitor setups with different wallpapers per screen: only the first wallpaper found is synced to the lockscreen/SDDM
- SDDM themes that don't use a `background=` key in `theme.conf` may not be supported

## License

MIT, see [LICENSE](LICENSE).
