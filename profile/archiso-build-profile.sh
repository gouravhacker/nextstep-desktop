#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root inside Arch Linux: sudo $0"
  exit 1
fi

PROFILE_NAME="nextstep-productivity"
WORK_DIR="${WORK_DIR:-/var/tmp/${PROFILE_NAME}}"
OUT_DIR="${OUT_DIR:-${PWD}/out}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
GARUDA_ISO="${GARUDA_ISO:-}"
NEXTSTEP_UEFI_ONLY="${NEXTSTEP_UEFI_ONLY:-0}"

WORK_DIR="$(realpath -m -- "${WORK_DIR}")"
OUT_DIR="$(realpath -m -- "${OUT_DIR}")"
case "${WORK_DIR}" in
  / | /var | /var/tmp | /tmp | /home | /root | /build)
    echo "Refusing unsafe build work directory: ${WORK_DIR}" >&2
    exit 2
    ;;
esac
if [[ "${WORK_DIR}" == "${SCRIPT_DIR}" || "${WORK_DIR}" == "${OUT_DIR}" ]]; then
  echo "The build work directory must be separate from source and output." >&2
  exit 2
fi

BUILD_PACKAGES=(archiso rsync libarchive squashfs-tools)
if ! pacman -Q "${BUILD_PACKAGES[@]}" >/dev/null 2>&1; then
  pacman -Sy --needed --noconfirm "${BUILD_PACKAGES[@]}"
fi

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}" "${OUT_DIR}"
cp -a /usr/share/archiso/configs/releng/. "${WORK_DIR}/"

archiso_mkinitcpio="${WORK_DIR}/airootfs/etc/mkinitcpio.conf.d/archiso.conf"
if [[ -f "${archiso_mkinitcpio}" ]]; then
  sed -i -E \
    's/(^HOOKS=\([^)]*)[[:space:]]memdisk([[:space:]])/\1\2/' \
    "${archiso_mkinitcpio}"
fi
install -d -m0755 "${WORK_DIR}/airootfs/etc/systemd/system-generators"
ln -sfn /dev/null \
  "${WORK_DIR}/airootfs/etc/systemd/system-generators/systemd-imds-generator"
sed -i \
  -e 's/^iso_name=.*/iso_name="nextstep-desktop"/' \
  -e 's/^iso_label=.*/iso_label="NEXTSTEP_202606"/' \
  -e 's|^iso_publisher=.*|iso_publisher="NextStep Desktop"|' \
  -e 's|^iso_application=.*|iso_application="NextStep Desktop Live and Installer"|' \
  "${WORK_DIR}/profiledef.sh"

if [[ "${NEXTSTEP_UEFI_ONLY}" == "1" ]]; then
  echo "==> Selecting a Rufus-friendly UEFI-only boot profile"
  sed -i \
    -e 's/^iso_name=.*/iso_name="nextstep-desktop-uefi"/' \
    "${WORK_DIR}/profiledef.sh"
  sed -i \
    "/^bootmodes=(/,/)/c\\bootmodes=('uefi.systemd-boot')" \
    "${WORK_DIR}/profiledef.sh"
fi
sed -i \
  -e "s/^airootfs_image_tool_options=.*/airootfs_image_tool_options=('-comp' 'lz4' '-b' '1M')/" \
  "${WORK_DIR}/profiledef.sh"

echo "==> Declaring executable permissions for NextStep tools"
{
  echo
  echo 'file_permissions+=('
  for script in "${SCRIPT_DIR}"/*.sh; do
    printf '  ["/opt/nextstep-os/%s"]="0:0:755"\n' "$(basename "${script}")"
  done
  for command in \
    nextstep-install \
    nextstep-setup-preflight \
    nextstep-first-login \
    nextstep-customize \
    nextstep-familiar-features \
    nextstep-gaming-mode \
    nextstep-windows-apps \
    nextstep-driver-center \
    nextstep-android \
    nextstep-install-bundle \
    nextstep-installer-autostart \
    nextstep-live-wallpaper \
    nextstep-local-ai \
    nextstep-widgets \
    glassos-toggle-widgets \
    glassos-launcher \
    nextstep-task \
    nextstep-setup \
    glassos-open-drawer \
    glassos-open-app-center \
    glassos-start-dock \
    glassos-dock-item \
    glassos-workspace-status \
    glassos-mode-status \
    glassos-music-status \
    glassos-apply-session-theme \
    glassos-session-bootstrap \
    glassos-control-center \
    glassos-power-menu; do
    printf '  ["/usr/local/bin/%s"]="0:0:755"\n' "${command}"
  done
  for command in \
    nextstep-gaming-mode-system \
    nextstep-android-setup \
    nextstep-update \
    nextstep-smart-priority \
    nextstep-scheduler \
    nextstep-desktop-layout \
    nextstep-secure-boot \
    nextstep-installer-backend; do
    printf '  ["/usr/local/sbin/%s"]="0:0:755"\n' "${command}"
  done
  echo ')'
} >> "${WORK_DIR}/profiledef.sh"

cat >> "${WORK_DIR}/profiledef.sh" <<'EOF'
file_permissions["/etc/sudoers.d/00-nextstep-live"]="0:0:440"
EOF

echo "==> Enabling Multilib for 32-bit graphics and compatibility packages"
sed -i \
  -e '/^#\[multilib\]/{s/^#//;n;s/^#//;}' \
  "${WORK_DIR}/pacman.conf"

echo "==> Adding workstation packages"
grep -Ev '^\s*(#|$)' "${SCRIPT_DIR}/packages.txt" |
  grep -vx snap-pac >> "${WORK_DIR}/packages.x86_64"
if [[ "${NEXTSTEP_UEFI_ONLY}" == "1" ]]; then
  sed -i '/^syslinux$/d' "${WORK_DIR}/packages.x86_64"
fi
sort -u -o "${WORK_DIR}/packages.x86_64" "${WORK_DIR}/packages.x86_64"

echo "==> Adding profile files to live image"
install -d "${WORK_DIR}/airootfs/opt/nextstep-os"
rsync -a --exclude='__pycache__/' --exclude='*.pyc' \
  --exclude='vendor/' \
  "${SCRIPT_DIR}/" "${WORK_DIR}/airootfs/opt/nextstep-os/"
chmod +x "${WORK_DIR}/airootfs/opt/nextstep-os/"*.sh

echo "==> Installing Cinnamon performance override"
install -Dm0644 "${SCRIPT_DIR}/zz-nextstep-cinnamon.gschema.override" \
  "${WORK_DIR}/airootfs/usr/share/glib-2.0/schemas/zz-nextstep-cinnamon.gschema.override"
install -Dm0644 "${SCRIPT_DIR}/assets/nextstep-desktop.png" \
  "${WORK_DIR}/airootfs/usr/share/backgrounds/nextstep/nextstep-desktop.png"
install -Dm0644 "${SCRIPT_DIR}/assets/nextstep-light-desktop.svg" \
  "${WORK_DIR}/airootfs/usr/share/backgrounds/nextstep/nextstep-light-desktop.svg"
install -Dm0644 "${SCRIPT_DIR}/assets/nextstep-glass-desktop.svg" \
  "${WORK_DIR}/airootfs/usr/share/backgrounds/nextstep/nextstep-glass-desktop.svg"
install -Dm0644 "${SCRIPT_DIR}/assets/nextstep-night-desktop.svg" \
  "${WORK_DIR}/airootfs/usr/share/backgrounds/nextstep/nextstep-night-desktop.svg"
if [[ -d "${SCRIPT_DIR}/assets/icons" ]]; then
  install -d -m0755 "${WORK_DIR}/airootfs/usr/share/icons/hicolor/scalable/apps"
  install -m0644 "${SCRIPT_DIR}/assets/icons/"*.svg \
    "${WORK_DIR}/airootfs/usr/share/icons/hicolor/scalable/apps/"
fi

echo "==> Installing the vendored WhiteSur GTK themes"
WHITESUR_VENDOR="${SCRIPT_DIR}/vendor/WhiteSur-gtk-theme"
install -d -m0755 \
  "${WORK_DIR}/airootfs/usr/share/themes" \
  "${WORK_DIR}/airootfs/usr/share/licenses/nextstep-whitesur"
for archive in WhiteSur-Light.tar.xz WhiteSur-Dark.tar.xz; do
  [[ -f "${WHITESUR_VENDOR}/${archive}" ]] || {
    echo "Missing vendored WhiteSur archive: ${archive}" >&2
    exit 1
  }
  bsdtar -xf "${WHITESUR_VENDOR}/${archive}" \
    -C "${WORK_DIR}/airootfs/usr/share/themes"
done
install -Dm0644 "${WHITESUR_VENDOR}/COPYING" \
  "${WORK_DIR}/airootfs/usr/share/licenses/nextstep-whitesur/COPYING"

if [[ -n "${GARUDA_ISO}" ]]; then
  if [[ ! -f "${GARUDA_ISO}" ]]; then
    echo "Garuda ISO not found: ${GARUDA_ISO}"
    exit 1
  fi

  echo "==> Importing the GUI layer from the supplied Garuda Cinnamon ISO"
  GARUDA_TMP="${WORK_DIR}/garuda-import"
  GARUDA_ROOT="${GARUDA_TMP}/root"
  mkdir -p "${GARUDA_TMP}" "${GARUDA_ROOT}"
  bsdtar -xOf "${GARUDA_ISO}" garuda/x86_64/desktopfs.sfs > "${GARUDA_TMP}/desktopfs.sfs"
  unsquashfs -no-progress -d "${GARUDA_ROOT}" "${GARUDA_TMP}/desktopfs.sfs" \
    'etc/skel/.cinnamon/*' \
    'etc/skel/.config/gtk-3.0/*' \
    'etc/skel/.gtkrc-2.0' \
    'etc/skel/.icons/default/*' \
    'usr/share/themes/Sweet-Dark/*' \
    'usr/share/icons/BeautyLine/*' \
    'usr/share/icons/Sweet-cursors/*' \
    'usr/share/icons/Warbird/*'

  rsync -a "${GARUDA_ROOT}/etc/skel/" "${WORK_DIR}/airootfs/etc/skel/"
  rsync -a "${GARUDA_ROOT}/usr/share/" "${WORK_DIR}/airootfs/usr/share/"
  rm -rf \
    "${WORK_DIR}/airootfs/etc/skel/.cinnamon/backgrounds" \
    "${WORK_DIR}/airootfs/etc/skel/.icons/default"
  find "${WORK_DIR}/airootfs/etc/skel/.cinnamon" -type f -name '*.json' -print0 |
    xargs -0 -r sed -i \
      -e 's|/usr/share/icons/garuda/garuda-white.png||g' \
      -e 's|/usr/share/wallpapers/garuda-wallpapers/background.jpg|/usr/share/backgrounds/nextstep/nextstep-night-desktop.svg|g' \
      -e 's|Sweet-Dark|WhiteSur-Dark|g' \
      -e 's|Papirus-Dark|Papirus-Dark|g'
else
  echo "==> GARUDA_ISO is unset; building without copied Garuda visual assets"
  echo "    Example: GARUDA_ISO=/path/to/garuda-cinnamon-linux-zen-260309.iso sudo -E $0"
fi

echo "==> Creating desktop application shortcuts"
NEXTSTEP_INCLUDE_INSTALLER=1 NEXTSTEP_ROOT="${WORK_DIR}/airootfs" "${SCRIPT_DIR}/desktop-layout.sh"

echo "==> Adding desktop widget dashboard"
install -Dm0755 "${SCRIPT_DIR}/nextstep-widgets.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-widgets"
install -d -m0755 \
  "${WORK_DIR}/airootfs/etc/xdg/conky/nextstep" \
  "${WORK_DIR}/airootfs/etc/skel/.config/conky/nextstep"
install -m0644 "${SCRIPT_DIR}/assets/conky/"*.conf \
  "${WORK_DIR}/airootfs/etc/xdg/conky/nextstep/"
install -m0644 "${SCRIPT_DIR}/assets/conky/"*.conf \
  "${WORK_DIR}/airootfs/etc/skel/.config/conky/nextstep/"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/xdg/autostart/nextstep-widgets.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=NextStep Widgets
Comment=Start the desktop dashboard widgets
Exec=/usr/local/bin/nextstep-widgets
OnlyShowIn=X-Cinnamon;
X-GNOME-Autostart-enabled=true
Terminal=false
NoDisplay=true
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/autostart/nextstep-widgets.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=NextStep Widgets
Comment=Start the desktop dashboard widgets
Exec=/usr/local/bin/nextstep-widgets
OnlyShowIn=X-Cinnamon;
X-GNOME-Autostart-enabled=true
Terminal=false
NoDisplay=true
EOF

echo "==> Adding live wallpaper engine and bundled NASA clips"
install -Dm0755 "${SCRIPT_DIR}/nextstep-live-wallpaper.py" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-live-wallpaper"
install -Dm0755 "${SCRIPT_DIR}/glassos-toggle-widgets.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-toggle-widgets"
install -Dm0755 "${SCRIPT_DIR}/glassos-launcher.py" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-launcher"
install -Dm0755 "${SCRIPT_DIR}/glassos-open-drawer.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-open-drawer"
install -Dm0755 "${SCRIPT_DIR}/glassos-open-app-center.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-open-app-center"
install -Dm0755 "${SCRIPT_DIR}/glassos-start-dock.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-start-dock"
install -Dm0755 "${SCRIPT_DIR}/glassos-dock-item.py" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-dock-item"
install -Dm0755 "${SCRIPT_DIR}/glassos-workspace-status.py" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-workspace-status"
install -Dm0755 "${SCRIPT_DIR}/glassos-mode-status.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-mode-status"
install -Dm0755 "${SCRIPT_DIR}/glassos-music-status.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-music-status"
install -Dm0755 "${SCRIPT_DIR}/glassos-apply-session-theme.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-apply-session-theme"
install -Dm0755 "${SCRIPT_DIR}/glassos-session-bootstrap.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-session-bootstrap"
install -Dm0755 "${SCRIPT_DIR}/glassos-control-center.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-control-center"
install -Dm0755 "${SCRIPT_DIR}/glassos-power-menu.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/glassos-power-menu"
install -d -m0755 "${WORK_DIR}/airootfs/etc/xdg/waybar" "${WORK_DIR}/airootfs/etc/xdg/swaync"
install -Dm0644 "${SCRIPT_DIR}/assets/waybar/glassos-config.jsonc" \
  "${WORK_DIR}/airootfs/etc/xdg/waybar/glassos-config.jsonc"
install -Dm0644 "${SCRIPT_DIR}/assets/waybar/glassos-style.css" \
  "${WORK_DIR}/airootfs/etc/xdg/waybar/glassos-style.css"
install -Dm0644 "${SCRIPT_DIR}/assets/waybar/glassos-dock.jsonc" \
  "${WORK_DIR}/airootfs/etc/xdg/waybar/glassos-dock.jsonc"
install -Dm0644 "${SCRIPT_DIR}/assets/waybar/glassos-dock.css" \
  "${WORK_DIR}/airootfs/etc/xdg/waybar/glassos-dock.css"
install -Dm0644 "${SCRIPT_DIR}/assets/swaync/config.json" \
  "${WORK_DIR}/airootfs/etc/xdg/swaync/config.json"
install -Dm0644 "${SCRIPT_DIR}/assets/swaync/style.css" \
  "${WORK_DIR}/airootfs/etc/xdg/swaync/style.css"
install -d -m0755 \
  "${WORK_DIR}/airootfs/usr/share/nextstep/live-wallpapers" \
  "${WORK_DIR}/airootfs/usr/share/doc/nextstep-os"
install -m0644 "${SCRIPT_DIR}/assets/live-wallpapers/"* \
  "${WORK_DIR}/airootfs/usr/share/nextstep/live-wallpapers/"
install -Dm0644 "${SCRIPT_DIR}/NASA-LIVE-WALLPAPERS.txt" \
  "${WORK_DIR}/airootfs/usr/share/doc/nextstep-os/NASA-LIVE-WALLPAPERS.txt"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/xdg/autostart/nextstep-live-wallpaper.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=NextStep Live Wallpaper
Comment=Start the animated desktop background
Exec=/usr/local/bin/nextstep-live-wallpaper --run
OnlyShowIn=X-Cinnamon;
X-GNOME-Autostart-enabled=true
Terminal=false
NoDisplay=true
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-live-wallpaper.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Live Wallpaper
Comment=Choose an animated NASA desktop background
Exec=/usr/local/bin/nextstep-live-wallpaper --picker
Icon=preferences-desktop-wallpaper
Categories=Settings;DesktopSettings;
Keywords=Wallpaper;Live;Animated;Background;
Terminal=false
StartupNotify=true
EOF

echo "==> Adding glossy dock-style desktop defaults"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/xdg/autostart/nextstep-plank.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=NextStep Dock
Comment=Start the glossy application dock
Exec=plank
OnlyShowIn=X-Cinnamon;
X-GNOME-Autostart-enabled=true
Terminal=false
NoDisplay=true
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/autostart/nextstep-plank.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=NextStep Dock
Comment=Start the glossy application dock
Exec=plank
OnlyShowIn=X-Cinnamon;
X-GNOME-Autostart-enabled=true
Terminal=false
NoDisplay=true
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/settings" <<'EOF'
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
install -d -m0755 "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/launchers"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/launchers/applications.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/nextstep-applications.desktop
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/launchers/files.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/nemo.desktop
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/launchers/browser.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/firefox.desktop
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/launchers/terminal.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/org.gnome.Terminal.desktop
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/launchers/ai.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/nextstep-local-ai.desktop
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/launchers/store.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/glassos-app-center.desktop
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/plank/dock1/launchers/settings.dockitem" <<'EOF'
[PlankItemsDockItemPreferences]
Launcher=file:///usr/share/applications/nextstep-customize.desktop
EOF


echo "==> Configuring system-wide fastfetch and shell integration on live image"
install -Dm0644 "${SCRIPT_DIR}/assets/fastfetch-config.jsonc" \
  "${WORK_DIR}/airootfs/etc/fastfetch/config.jsonc"
if ! grep -q "fastfetch" "${WORK_DIR}/airootfs/etc/bash.bashrc" 2>/dev/null; then
  cat >> "${WORK_DIR}/airootfs/etc/bash.bashrc" <<'EOF'
if [[ $- == *i* && -t 1 && "${TERM:-dumb}" != dumb ]] && command -v fastfetch >/dev/null 2>&1; then
  fastfetch
fi
EOF
fi

echo "==> Configuring the lightweight Spotlight-style application search"
install -Dm0644 "${SCRIPT_DIR}/assets/rofi-config.rasi" \
  "${WORK_DIR}/airootfs/etc/rofi/config.rasi"
install -Dm0644 "${SCRIPT_DIR}/assets/nextstep-spotlight.rasi" \
  "${WORK_DIR}/airootfs/usr/share/rofi/themes/nextstep-spotlight.rasi"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-search.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Search
Comment=Find applications, commands, and open windows
Exec=rofi -show drun
Icon=system-search
Categories=Utility;
Keywords=Search;Applications;Commands;Windows;
Terminal=false
EOF

echo "==> Preparing the live user's desktop profile"

install -d -m0755 -o 1000 -g 1000 "${WORK_DIR}/airootfs/home/nextstep"
cp -a "${WORK_DIR}/airootfs/etc/skel/." "${WORK_DIR}/airootfs/home/nextstep/"
chown -R 1000:1000 "${WORK_DIR}/airootfs/home/nextstep"

echo "==> Adding zram and sysctl defaults"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/systemd/zram-generator.conf" <<'EOF'
[zram0]
zram-size = min(ram / 3, 8192)
compression-algorithm = lz4
swap-priority = 100
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/sysctl.d/90-nextstep-productivity.conf" <<'EOF'
vm.swappiness = 100
vm.vfs_cache_pressure = 75
kernel.nmi_watchdog = 0
EOF

echo "==> Enabling live services"
mkdir -p "${WORK_DIR}/airootfs/etc/systemd/system/multi-user.target.wants"
ln -sf /usr/lib/systemd/system/NetworkManager.service "${WORK_DIR}/airootfs/etc/systemd/system/multi-user.target.wants/NetworkManager.service"
ln -sf /usr/lib/systemd/system/irqbalance.service "${WORK_DIR}/airootfs/etc/systemd/system/multi-user.target.wants/irqbalance.service"
ln -sf /usr/lib/systemd/system/power-profiles-daemon.service "${WORK_DIR}/airootfs/etc/systemd/system/multi-user.target.wants/power-profiles-daemon.service"
ln -sf /usr/lib/systemd/system/apparmor.service "${WORK_DIR}/airootfs/etc/systemd/system/multi-user.target.wants/apparmor.service"
ln -sf /usr/lib/systemd/system/firewalld.service "${WORK_DIR}/airootfs/etc/systemd/system/multi-user.target.wants/firewalld.service"
ln -sf /usr/lib/systemd/system/auditd.service "${WORK_DIR}/airootfs/etc/systemd/system/multi-user.target.wants/auditd.service"
ln -sf /usr/lib/systemd/system/lightdm.service "${WORK_DIR}/airootfs/etc/systemd/system/display-manager.service"

echo "==> Adding security baseline files to the live image"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/sysctl.d/95-nextstep-security.conf" <<'EOF'
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
kernel.yama.ptrace_scope = 1
kernel.perf_event_paranoid = 3
kernel.unprivileged_bpf_disabled = 1
kernel.kexec_load_disabled = 1
kernel.sysrq = 0
fs.protected_fifos = 2
fs.protected_regular = 2
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
fs.suid_dumpable = 0
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.tcp_syncookies = 1
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
EOF

echo "==> Adding graphics and responsiveness defaults to the live image"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/sysctl.d/91-nextstep-performance.conf" <<'EOF'
vm.swappiness = 100
vm.vfs_cache_pressure = 75
vm.dirty_background_bytes = 33554432
vm.dirty_bytes = 134217728
vm.page-cluster = 0
vm.max_map_count = 2147483642
vm.compaction_proactiveness = 0
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
fs.inotify.max_user_watches = 1048576
fs.inotify.max_user_instances = 1024
kernel.sched_autogroup_enabled = 1
kernel.nmi_watchdog = 0
EOF

echo "==> Adding smart task priorities to the live image"
NEXTSTEP_ROOT="${WORK_DIR}/airootfs" "${SCRIPT_DIR}/smart-priority.sh"
NEXTSTEP_ROOT="${WORK_DIR}/airootfs" "${SCRIPT_DIR}/scheduler-control.sh"

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/environment.d/90-nextstep-graphics.conf" <<'EOF'
QT_AUTO_SCREEN_SCALE_FACTOR=1
SDL_VIDEODRIVER=wayland,x11
MESA_SHADER_CACHE_MAX_SIZE=2G
MESA_DISK_CACHE_SINGLE_FILE=1
__GL_SHADER_DISK_CACHE=1
__GL_SHADER_DISK_CACHE_SIZE=2147483648
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/gamemode.ini" <<'EOF'
[general]
renice=15
softrealtime=auto
inhibit_screensaver=1
desiredgov=performance
ioprio=0

EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/lightdm/lightdm.conf.d/90-nextstep-cinnamon.conf" <<'EOF'
[Seat:*]
greeter-session=lightdm-slick-greeter
user-session=hyprland
autologin-user=nextstep
autologin-user-timeout=0
autologin-session=hyprland
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/lightdm/slick-greeter.conf" <<'EOF'
[Greeter]
draw-user-backgrounds=false
background=/usr/share/backgrounds/nextstep/nextstep-glass-desktop.svg
theme-name=WhiteSur-Light
icon-theme-name=Papirus
cursor-theme-name=Sweet-cursors
font-name=Noto Sans 10
EOF

echo "==> Adding first boot and installer launchers"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-applications.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Applications
Comment=Open the application menu
Exec=/usr/local/bin/glassos-open-drawer
Icon=nextstep-apps
Terminal=false
StartupNotify=false
Categories=Utility;
EOF
install -Dm0755 "${SCRIPT_DIR}/nextstep-install.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-install"
install -Dm0755 "${SCRIPT_DIR}/setup-preflight.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-setup-preflight"
install -Dm0755 "${SCRIPT_DIR}/first-login.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-first-login"
install -Dm0755 "${SCRIPT_DIR}/customize.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-customize"
install -Dm0755 "${SCRIPT_DIR}/familiar-features.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-familiar-features"
install -Dm0755 "${SCRIPT_DIR}/gaming-mode.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-gaming-mode"
install -Dm0755 "${SCRIPT_DIR}/gaming-mode-system.sh" \
  "${WORK_DIR}/airootfs/usr/local/sbin/nextstep-gaming-mode-system"
install -Dm0755 "${SCRIPT_DIR}/windows-app-center.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-windows-apps"
install -Dm0755 "${SCRIPT_DIR}/driver-center.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-driver-center"
install -Dm0755 "${SCRIPT_DIR}/android-setup.sh" \
  "${WORK_DIR}/airootfs/usr/local/sbin/nextstep-android-setup"
install -Dm0755 "${SCRIPT_DIR}/android-launch.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-android"
install -Dm0755 "${SCRIPT_DIR}/install-bundle.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-install-bundle"
install -Dm0755 "${SCRIPT_DIR}/installer-autostart.sh" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-installer-autostart"
install -Dm0755 "${SCRIPT_DIR}/update-control.sh" \
  "${WORK_DIR}/airootfs/usr/local/sbin/nextstep-update"
install -Dm0755 "${SCRIPT_DIR}/smart-priority.sh" \
  "${WORK_DIR}/airootfs/usr/local/sbin/nextstep-smart-priority"
install -Dm0755 "${SCRIPT_DIR}/scheduler-control.sh" \
  "${WORK_DIR}/airootfs/usr/local/sbin/nextstep-scheduler"
install -Dm0755 "${SCRIPT_DIR}/desktop-layout.sh" \
  "${WORK_DIR}/airootfs/usr/local/sbin/nextstep-desktop-layout"
install -Dm0755 "${SCRIPT_DIR}/secure-boot-setup.sh" \
  "${WORK_DIR}/airootfs/usr/local/sbin/nextstep-secure-boot"
install -Dm0755 "${SCRIPT_DIR}/nextstep-setup.py" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-setup"
install -Dm0755 "${SCRIPT_DIR}/nextstep-local-ai.py" \
  "${WORK_DIR}/airootfs/usr/local/bin/nextstep-local-ai"
install -Dm0755 "${SCRIPT_DIR}/nextstep-installer-backend.sh" \
  "${WORK_DIR}/airootfs/usr/local/sbin/nextstep-installer-backend"

echo "==> Creating the automatic graphical live session"
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/lib/sysusers.d/nextstep-live.conf" <<'EOF'
g autologin -
u nextstep 1000 "NextStep Live User" /home/nextstep /bin/bash
m nextstep wheel
m nextstep autologin
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/hostname" <<'EOF'
nextstep-live
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/systemd/system/nextstep-live-user.service" <<'EOF'
[Unit]
Description=Prepare the passwordless NextStep live account
ConditionPathExists=/run/archiso
After=systemd-sysusers.service
Before=lightdm.service

[Service]
Type=oneshot
ExecStart=/usr/bin/chown -R nextstep:nextstep /home/nextstep
ExecStart=/usr/bin/passwd -d nextstep
EOF
install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/systemd/system/lightdm.service.d/10-nextstep-live-user.conf" <<'EOF'
[Unit]
Requires=nextstep-live-user.service
After=nextstep-live-user.service
EOF
install -Dm0440 /dev/stdin "${WORK_DIR}/airootfs/etc/sudoers.d/00-nextstep-live" <<'EOF'
nextstep ALL=(root) NOPASSWD: /usr/local/sbin/nextstep-installer-backend, /usr/bin/gparted, /usr/bin/systemctl reboot, /usr/bin/systemctl poweroff
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-customize.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=NextStep Control Center
Comment=Personalize appearance, input, apps, power, updates, and security
Exec=/usr/local/bin/glassos-control-center
Icon=nextstep-control
Categories=Settings;
Keywords=Customize;Theme;Display;Mouse;Touchpad;Power;Android;Security;
Terminal=false
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-windows-apps.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Windows Apps
Comment=Install supported Windows EXE and MSI applications in separate environments
Exec=nextstep-windows-apps
Icon=nextstep-windows
Categories=Utility;
MimeType=application/x-ms-dos-executable;application/x-msi;
Keywords=Windows;EXE;MSI;Wine;Lutris;
Terminal=false
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-windows-installer.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Install Windows Application
Exec=nextstep-windows-apps %f
Icon=nextstep-windows
MimeType=application/x-ms-dos-executable;application/x-msi;
NoDisplay=true
Terminal=false
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-driver-center.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Hardware Drivers
Comment=Install and inspect native Linux graphics and firmware drivers
Exec=nextstep-driver-center
Icon=nextstep-drivers
Categories=Settings;HardwareSettings;
Keywords=Driver;GPU;Graphics;NVIDIA;AMD;Intel;Firmware;
Terminal=false
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-gaming-mode.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Gaming Mode
Comment=Toggle maximum foreground performance without disabling security
Exec=nextstep-gaming-mode toggle
Icon=nextstep-gaming
Categories=Game;
Keywords=Gaming;Performance;Latency;FPS;
Terminal=false
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-familiar-features.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Familiar Features
Comment=Set up familiar productivity, phone, backup, gaming, and compatibility tools
Exec=nextstep-familiar-features
Icon=nextstep-features
Categories=Settings;
Keywords=Windows;Phone;Clipboard;Backup;Restore;Gaming;Sandbox;Remote;
Terminal=false
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/xdg/autostart/nextstep-first-login.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Welcome
Exec=/usr/local/bin/nextstep-first-login
OnlyShowIn=X-Cinnamon;
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-install.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Install NextStep Desktop
Comment=Install NextStep Desktop on this computer
Exec=/usr/local/bin/nextstep-setup
Icon=nextstep-install
Categories=System;
Terminal=false
StartupNotify=true
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/usr/share/applications/nextstep-local-ai.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=NextStep AI
Comment=Use local models or an optional cloud AI provider
Exec=/usr/local/bin/nextstep-local-ai
Icon=nextstep-ai
Categories=Utility;Education;
Keywords=AI;Chat;Local;Private;Ollama;
Terminal=false
StartupNotify=true
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/xdg/autostart/nextstep-installer.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Install NextStep Desktop
Exec=/usr/local/bin/nextstep-installer-autostart
OnlyShowIn=X-Cinnamon;
NoDisplay=true
X-GNOME-Autostart-enabled=true
X-GNOME-Autostart-Delay=1
StartupNotify=false
EOF

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/skel/.config/autostart/nextstep-installer.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Install NextStep Desktop
Exec=/usr/local/bin/nextstep-installer-autostart
OnlyShowIn=X-Cinnamon;
NoDisplay=true
X-GNOME-Autostart-enabled=true
X-GNOME-Autostart-Delay=1
StartupNotify=false
EOF
install -Dm0644 "${WORK_DIR}/airootfs/etc/skel/.config/autostart/nextstep-installer.desktop" \
  "${WORK_DIR}/airootfs/home/nextstep/.config/autostart/nextstep-installer.desktop"
chown 1000:1000 "${WORK_DIR}/airootfs/home/nextstep/.config/autostart/nextstep-installer.desktop"

install -Dm0644 /dev/stdin "${WORK_DIR}/airootfs/etc/xdg/mimeapps.list" <<'EOF'
[Default Applications]
inode/directory=nemo.desktop
text/plain=xed.desktop
application/pdf=xreader.desktop
image/jpeg=xviewer.desktop
image/png=xviewer.desktop
text/html=firefox.desktop
x-scheme-handler/http=firefox.desktop
x-scheme-handler/https=firefox.desktop

[Added Associations]
application/x-ms-dos-executable=nextstep-windows-installer.desktop;
application/x-msi=nextstep-windows-installer.desktop;
EOF

echo "==> Branding boot menus"
find "${WORK_DIR}" -type f \( -name '*.conf' -o -name '*.cfg' \) -print0 |
  xargs -0 sed -i \
    -e 's/Arch Linux install medium/NextStep Desktop/g' \
    -e 's/MENU TITLE Arch Linux/MENU TITLE NextStep Desktop/g' \
    -e 's/Arch Linux/NextStep Desktop/g'
find "${WORK_DIR}/syslinux" -type f -name '*.cfg' -print0 2>/dev/null |
  xargs -0 -r sed -i -E '/^[[:space:]]*MENU BACKGROUND[[:space:]]/d'

echo "==> Hiding verbose boot output"
find "${WORK_DIR}/syslinux" "${WORK_DIR}/efiboot" -type f \( -name '*.cfg' -o -name '*.conf' \) -print0 2>/dev/null |
  xargs -0 -r sed -i -E \
    '/^[[:space:]]*(APPEND|options)[[:space:]]/ s/$/ quiet loglevel=3 rd.systemd.show_status=auto vt.global_cursor_default=0 nowatchdog/'

echo "==> Building ISO"
mkarchiso -v -w "${WORK_DIR}/work" -o "${OUT_DIR}" "${WORK_DIR}"

echo "Done. ISO output directory: ${OUT_DIR}"
