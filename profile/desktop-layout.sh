#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

ROOT="${NEXTSTEP_ROOT:-}"
INCLUDE_INSTALLER="${NEXTSTEP_INCLUDE_INSTALLER:-0}"
SKEL_DESKTOP="${ROOT}/etc/skel/Desktop"
SKEL_PLANK="${ROOT}/etc/skel/.config/plank/dock1"

write_launcher() {
  local filename="$1"
  local name="$2"
  local comment="$3"
  local command="$4"
  local icon="$5"

  install -Dm0755 /dev/stdin "${SKEL_DESKTOP}/${filename}" <<EOF
[Desktop Entry]
Type=Application
Name=${name}
Comment=${comment}
Exec=${command}
Icon=${icon}
Terminal=false
StartupNotify=true
EOF
}

install -d -m0755 "${SKEL_DESKTOP}"

if [[ "${INCLUDE_INSTALLER}" == "1" || ( -z "${ROOT}" && -d /run/archiso ) ]]; then
  write_launcher install-nextstep.desktop \
    "Install NextStep" "Install NextStep Desktop on this computer" \
    nextstep-install nextstep-install
fi
write_launcher applications.desktop \
  "Applications" "Open the application menu" \
  glassos-open-drawer nextstep-apps
write_launcher files.desktop \
  "Files" "Browse files and connected drives" \
  nemo system-file-manager
write_launcher app-store.desktop \
  "App Store" "Find and install applications" \
  glassos-open-app-center system-software-install
write_launcher local-ai.desktop \
  "NextStep AI" "Use local models or an optional cloud AI provider" \
  nextstep-local-ai nextstep-ai
write_launcher control-center.desktop \
  "Control Center" "Personalize the desktop and system" \
  glassos-control-center nextstep-control
write_launcher hardware-drivers.desktop \
  "Hardware Drivers" "Inspect and install native hardware drivers" \
  nextstep-driver-center nextstep-drivers

install -d -m0755 "${SKEL_PLANK}/launchers"
install -Dm0644 /dev/stdin "${SKEL_PLANK}/settings" <<'EOF'
[PlankDockPreferences]
CurrentWorkspaceOnly=false
DockItems=applications.dockitem;;files.dockitem;;browser.dockitem;;terminal.dockitem;;ai.dockitem;;store.dockitem;;settings.dockitem
HideDelay=0
HideMode=1
IconSize=48
ItemsAlignment=center
LockItems=true
Monitor=
Offset=0
PinnedOnly=true
Position=3
PressureReveal=false
ShowDockItem=false
Theme=GlassOS
TooltipsEnabled=true
UnhideDelay=0
ZoomEnabled=true
ZoomPercent=112
EOF
install -Dm0644 /dev/stdin "${SKEL_PLANK}/launchers/applications.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/nextstep-applications.desktop
EOF
install -Dm0644 /dev/stdin "${SKEL_PLANK}/launchers/files.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/nemo.desktop
EOF
install -Dm0644 /dev/stdin "${SKEL_PLANK}/launchers/browser.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/firefox.desktop
EOF
install -Dm0644 /dev/stdin "${SKEL_PLANK}/launchers/terminal.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/org.gnome.Terminal.desktop
EOF
install -Dm0644 /dev/stdin "${SKEL_PLANK}/launchers/ai.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/nextstep-local-ai.desktop
EOF
install -Dm0644 /dev/stdin "${SKEL_PLANK}/launchers/store.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/glassos-app-center.desktop
EOF
install -Dm0644 /dev/stdin "${SKEL_PLANK}/launchers/settings.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/nextstep-customize.desktop
EOF

if [[ -z "${ROOT}" ]]; then
  while IFS=: read -r _user _ uid gid _ home shell; do
    (( uid >= 1000 && uid < 60000 )) || continue
    [[ "${shell}" != */nologin && "${shell}" != */false ]] || continue
    [[ -d "${home}" ]] || continue

    install -d -m0755 -o "${uid}" -g "${gid}" "${home}/Desktop"
    cp -a "${SKEL_DESKTOP}/." "${home}/Desktop/"
    install -d -m0755 -o "${uid}" -g "${gid}" "${home}/.config/plank"
    cp -a "${SKEL_PLANK%/dock1}"/. "${home}/.config/plank/"
    chown -R "${uid}:${gid}" "${home}/Desktop"
    chown -R "${uid}:${gid}" "${home}/.config/plank"
    chmod 0755 "${home}/Desktop/"*.desktop
  done < <(getent passwd)
fi

echo "Desktop launchers installed."
