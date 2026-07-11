#!/usr/bin/env bash
set -euo pipefail

export XDG_CURRENT_DESKTOP=GlassOS
export XDG_SESSION_DESKTOP=GlassOS
export QT_QPA_PLATFORM=wayland
export QT_QPA_PLATFORMTHEME=qt6ct
export QT_STYLE_OVERRIDE=kvantum
export XCURSOR_THEME=Sweet-cursors
export XCURSOR_SIZE=24
export GTK_THEME=WhiteSur-Dark
export ICON_THEME=Papirus-Dark

/usr/local/bin/glassos-apply-session-theme >/dev/null 2>&1 || true
systemctl --user daemon-reload >/dev/null 2>&1 || true
systemctl --user start glassos-session.target
