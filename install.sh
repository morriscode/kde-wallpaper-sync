#!/bin/bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

info()    { echo "[kde-wallpaper-sync] $*"; }
success() { echo "[kde-wallpaper-sync] ✓ $*"; }
warn()    { echo "[kde-wallpaper-sync] WARNING: $*" >&2; }
die()     { echo "[kde-wallpaper-sync] ERROR: $*" >&2; exit 1; }

# ── Dependencies ──────────────────────────────────────────────────────────────

check_deps() {
    local missing=()
    command -v kwriteconfig6 &>/dev/null || missing+=("kwriteconfig6 (KDE)")
    command -v inotifywait &>/dev/null   || missing+=("inotifywait (inotify-tools)")

    if (( ${#missing[@]} )); then
        echo "Missing dependencies:"
        printf '  - %s\n' "${missing[@]}"

        if command -v pacman &>/dev/null; then
            info "Installing via pacman..."
            sudo pacman -S --noconfirm inotify-tools
        elif command -v apt-get &>/dev/null; then
            info "Installing via apt..."
            sudo apt-get install -y inotify-tools
        elif command -v dnf &>/dev/null; then
            info "Installing via dnf..."
            sudo dnf install -y inotify-tools
        else
            die "Please install the missing dependencies manually and re-run."
        fi
    fi
}

# ── Login manager detection ───────────────────────────────────────────────────

get_display_manager() {
    local unit
    unit="$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || true)"
    case "$(basename "$unit")" in
        plasmalogin.service) echo plasmalogin ;;
        sddm.service)        echo sddm ;;
        *)                   echo "" ;;
    esac
}

get_sddm_theme() {
    local theme
    theme=$(grep -rh "^Current=" /etc/sddm.conf.d/ 2>/dev/null | tail -1 | cut -d= -f2)
    if [[ -z "$theme" ]]; then
        theme=$(grep "^Current=" /etc/sddm.conf 2>/dev/null | cut -d= -f2)
    fi
    echo "${theme:-breeze}"
}

# ── Install ───────────────────────────────────────────────────────────────────

check_deps

DM="$(get_display_manager)"
case "$DM" in
    plasmalogin)
        HELPER=plasmalogin-set-wallpaper
        info "Detected login manager: plasmalogin"
        ;;
    sddm)
        HELPER=sddm-set-background
        SDDM_THEME="$(get_sddm_theme)"
        info "Detected login manager: SDDM (theme: $SDDM_THEME)"
        if [[ ! -f "/usr/share/sddm/themes/$SDDM_THEME/theme.conf" ]]; then
            warn "SDDM theme config not found at /usr/share/sddm/themes/$SDDM_THEME/theme.conf"
            warn "Login screen sync will not work until the theme is corrected."
        fi
        ;;
    *)
        HELPER=""
        warn "Login manager is neither SDDM nor plasmalogin; only the lockscreen will be synced."
        ;;
esac

# User watcher script
install -Dm755 "$REPO_DIR/scripts/wallpaper-sync" "$HOME/.local/bin/wallpaper-sync"
success "Installed wallpaper-sync → ~/.local/bin/wallpaper-sync"

if [[ -n "$HELPER" ]]; then
    # Root helper
    sudo install -Dm755 -o root -g root "$REPO_DIR/scripts/$HELPER" "/usr/local/bin/$HELPER"
    success "Installed $HELPER → /usr/local/bin/$HELPER"

    # Sudoers rule (validated with visudo before it goes live; a broken file in sudoers.d can lock you out of sudo)
    SUDOERS_TMP="$(mktemp)"
    echo "$USER ALL=(root) NOPASSWD: /usr/local/bin/$HELPER" > "$SUDOERS_TMP"
    if ! sudo visudo -cqf "$SUDOERS_TMP"; then
        rm -f "$SUDOERS_TMP"
        die "generated sudoers rule failed validation; nothing installed in /etc/sudoers.d"
    fi
    sudo install -m 440 -o root -g root "$SUDOERS_TMP" /etc/sudoers.d/kde-wallpaper-sync
    rm -f "$SUDOERS_TMP"
    # Older installs used this name.
    sudo rm -f /etc/sudoers.d/sddm-wallpaper
    success "Installed sudoers rule → /etc/sudoers.d/kde-wallpaper-sync"
fi

# Systemd user service
install -Dm644 "$REPO_DIR/systemd/wallpaper-sync.service" \
    "$HOME/.config/systemd/user/wallpaper-sync.service"
systemctl --user daemon-reload
systemctl --user enable wallpaper-sync.service
systemctl --user restart wallpaper-sync.service
success "Enabled and started wallpaper-sync.service"

echo ""
echo "Done. Change your desktop wallpaper in KDE and it will sync automatically."
