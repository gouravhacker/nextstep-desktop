#!/usr/bin/env bash
set -euo pipefail

stamp="${XDG_STATE_HOME:-${HOME}/.local/state}/glassos/theme-applied"
mkdir -p "$(dirname "${stamp}")"

if [[ ! -f "${stamp}" ]]; then
  /usr/local/bin/glassos-install-user-theme >/dev/null 2>&1 || true
  install -d -m0755 "${HOME}/.config/Kvantum" "${HOME}/.config/qt5ct" "${HOME}/.config/qt6ct"
  cat > "${HOME}/.config/Kvantum/kvantum.kvconfig" <<'EOF'
[General]
theme=GlassOSInfinity
EOF
  cat > "${HOME}/.config/qt5ct/qt5ct.conf" <<'EOF'
[Appearance]
icon_theme=Papirus-Dark
standard_dialogs=gtk3
style=kvantum
EOF
  cat > "${HOME}/.config/qt6ct/qt6ct.conf" <<'EOF'
[Appearance]
icon_theme=Papirus-Dark
standard_dialogs=gtk3
style=kvantum
EOF
fi

if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.interface gtk-theme 'WhiteSur-Dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-theme 'Sweet-cursors' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface font-name 'Inter 10' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
fi

touch "${stamp}"
