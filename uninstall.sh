#!/bin/bash
set -euo pipefail

info()    { echo "[kde-wallpaper-sync] $*"; }
success() { echo "[kde-wallpaper-sync] ✓ $*"; }

systemctl --user disable --now wallpaper-sync.service 2>/dev/null && success "Stopped and disabled wallpaper-sync.service" || true

rm -f "$HOME/.config/systemd/user/wallpaper-sync.service"
systemctl --user daemon-reload
success "Removed systemd service"

rm -f "$HOME/.local/bin/wallpaper-sync"
success "Removed wallpaper-sync"

sudo rm -f /usr/local/bin/sddm-set-background
success "Removed sddm-set-background"

sudo rm -f /etc/sudoers.d/sddm-wallpaper
success "Removed sudoers rule"

echo ""
echo "Uninstalled. Your wallpaper settings are unchanged."
