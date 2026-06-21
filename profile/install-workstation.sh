#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

echo "==> Enabling multilib for Wine support if not already enabled"
if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
  cp /etc/pacman.conf /etc/pacman.conf.before-nextstep-profile
  cat >> /etc/pacman.conf <<'EOF'

[multilib]
Include = /etc/pacman.d/mirrorlist
EOF
fi

echo "==> Fully updating and installing workstation packages"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
mapfile -t PACKAGES < <(
  grep -Ev '^\s*(#|$)' "${SCRIPT_DIR}/packages.txt" |
    grep -vx snap-pac
)
if [[ "${NEXTSTEP_SKIP_PACKAGE_INSTALL:-0}" != "1" ]]; then
  pacman -Syu --needed --noconfirm "${PACKAGES[@]}"
fi

echo "==> Writing zram configuration"
install -Dm0644 /dev/stdin /etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = min(ram / 3, 8192)
compression-algorithm = lz4
swap-priority = 100
EOF

echo "==> Writing sysctl responsiveness defaults"
install -Dm0644 /dev/stdin /etc/sysctl.d/90-nextstep-productivity.conf <<'EOF'
vm.swappiness = 100
vm.vfs_cache_pressure = 75
kernel.nmi_watchdog = 0
EOF

echo "==> Setting journald storage limits"
install -Dm0644 /dev/stdin /etc/systemd/journald.conf.d/90-nextstep-productivity.conf <<'EOF'
[Journal]
SystemMaxUse=512M
RuntimeMaxUse=128M
EOF

echo "==> Enabling core services"
systemctl enable NetworkManager.service
systemctl enable lightdm.service
systemctl enable power-profiles-daemon.service
systemctl enable irqbalance.service
systemctl enable firewalld.service
systemctl enable apparmor.service
systemctl enable auditd.service

install -Dm0644 /dev/stdin /etc/lightdm/lightdm.conf.d/90-nextstep-session.conf <<'EOF'
[Seat:*]
greeter-session=lightdm-slick-greeter
user-session=cinnamon
EOF

echo "==> Installing first-login experience"
install -Dm0755 "${SCRIPT_DIR}/first-login.sh" /usr/local/bin/nextstep-first-login
install -Dm0755 "${SCRIPT_DIR}/install-bundle.sh" /usr/local/bin/nextstep-install-bundle
install -Dm0755 "${SCRIPT_DIR}/android-setup.sh" /usr/local/sbin/nextstep-android-setup
install -Dm0755 "${SCRIPT_DIR}/android-launch.sh" /usr/local/bin/nextstep-android
install -Dm0755 "${SCRIPT_DIR}/customize.sh" /usr/local/bin/nextstep-customize
install -Dm0755 "${SCRIPT_DIR}/familiar-features.sh" /usr/local/bin/nextstep-familiar-features
install -Dm0755 "${SCRIPT_DIR}/gaming-mode.sh" /usr/local/bin/nextstep-gaming-mode
install -Dm0755 "${SCRIPT_DIR}/gaming-mode-system.sh" /usr/local/sbin/nextstep-gaming-mode-system
install -Dm0755 "${SCRIPT_DIR}/windows-app-center.sh" /usr/local/bin/nextstep-windows-apps
install -Dm0755 "${SCRIPT_DIR}/driver-center.sh" /usr/local/bin/nextstep-driver-center
install -Dm0755 "${SCRIPT_DIR}/update-control.sh" /usr/local/sbin/nextstep-update
install -Dm0755 "${SCRIPT_DIR}/smart-priority.sh" /usr/local/sbin/nextstep-smart-priority
install -Dm0755 "${SCRIPT_DIR}/scheduler-control.sh" /usr/local/sbin/nextstep-scheduler
install -Dm0755 "${SCRIPT_DIR}/desktop-layout.sh" /usr/local/sbin/nextstep-desktop-layout
install -Dm0755 "${SCRIPT_DIR}/secure-boot-setup.sh" /usr/local/sbin/nextstep-secure-boot

install -Dm0644 /dev/stdin /usr/share/applications/nextstep-customize.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=NextStep Control Center
Comment=Personalize appearance, input, apps, power, updates, and security
Exec=nextstep-customize
Icon=preferences-system
Categories=Settings;
Keywords=Customize;Theme;Display;Mouse;Touchpad;Power;Android;Security;
Terminal=false
EOF

install -Dm0644 /dev/stdin /usr/share/applications/nextstep-windows-apps.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Windows Apps
Comment=Install supported Windows EXE and MSI applications in separate environments
Exec=nextstep-windows-apps
Icon=application-x-executable
Categories=Utility;
MimeType=application/x-ms-dos-executable;application/x-msi;
Keywords=Windows;EXE;MSI;Wine;Lutris;
Terminal=false
EOF

install -Dm0644 /dev/stdin /usr/share/applications/nextstep-windows-installer.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Install Windows Application
Exec=nextstep-windows-apps %f
Icon=application-x-executable
MimeType=application/x-ms-dos-executable;application/x-msi;
NoDisplay=true
Terminal=false
EOF

install -Dm0644 /dev/stdin /usr/share/applications/nextstep-driver-center.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Hardware Drivers
Comment=Install and inspect native Linux graphics and firmware drivers
Exec=nextstep-driver-center
Icon=video-display
Categories=Settings;HardwareSettings;
Keywords=Driver;GPU;Graphics;NVIDIA;AMD;Intel;Firmware;
Terminal=false
EOF

install -Dm0644 /dev/stdin /usr/share/applications/nextstep-gaming-mode.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Gaming Mode
Comment=Toggle maximum foreground performance without disabling security
Exec=nextstep-gaming-mode toggle
Icon=input-gaming
Categories=Game;
Keywords=Gaming;Performance;Latency;FPS;
Terminal=false
EOF

install -Dm0644 /dev/stdin /usr/share/applications/nextstep-familiar-features.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Familiar Features
Comment=Set up familiar productivity, phone, backup, gaming, and compatibility tools
Exec=nextstep-familiar-features
Icon=preferences-desktop
Categories=Settings;
Keywords=Windows;Phone;Clipboard;Backup;Restore;Gaming;Sandbox;Remote;
Terminal=false
EOF

install -Dm0644 /dev/stdin /usr/share/applications/nextstep-android.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Phone Apps
Comment=Run Android applications in a host-kernel container
Exec=nextstep-android
Icon=phone
Categories=Utility;
Terminal=false
EOF
install -Dm0644 /dev/stdin /etc/xdg/autostart/nextstep-first-login.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Welcome
Exec=/usr/local/bin/nextstep-first-login
OnlyShowIn=X-Cinnamon;
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF

echo "==> Creating an icon-first desktop layout"
/usr/local/sbin/nextstep-desktop-layout

echo "==> Applying the glossy light desktop defaults"
WHITESUR_VENDOR="${SCRIPT_DIR}/vendor/WhiteSur-gtk-theme"
if [[ -d "${WHITESUR_VENDOR}" ]]; then
  install -d -m0755 /usr/share/themes /usr/share/licenses/nextstep-whitesur
  for archive in WhiteSur-Light.tar.xz WhiteSur-Dark.tar.xz; do
    [[ -f "${WHITESUR_VENDOR}/${archive}" ]] &&
      bsdtar -xf "${WHITESUR_VENDOR}/${archive}" -C /usr/share/themes
  done
  [[ -f "${WHITESUR_VENDOR}/COPYING" ]] &&
    install -Dm0644 "${WHITESUR_VENDOR}/COPYING" \
      /usr/share/licenses/nextstep-whitesur/COPYING
fi
install -Dm0644 "${SCRIPT_DIR}/zz-nextstep-cinnamon.gschema.override" \
  /usr/share/glib-2.0/schemas/zz-nextstep-cinnamon.gschema.override
if command -v glib-compile-schemas >/dev/null 2>&1; then
  glib-compile-schemas /usr/share/glib-2.0/schemas
fi
for wallpaper in \
  nextstep-light-desktop.svg \
  nextstep-glass-desktop.svg; do
  if [[ -f "${SCRIPT_DIR}/assets/${wallpaper}" ]]; then
    install -Dm0644 "${SCRIPT_DIR}/assets/${wallpaper}" \
      "/usr/share/backgrounds/nextstep/${wallpaper}"
  fi
done
install -Dm0644 "${SCRIPT_DIR}/dual-boot-guide.txt" \
  /usr/share/doc/nextstep-os/dual-boot-guide.txt
install -Dm0644 /dev/stdin /etc/xdg/autostart/nextstep-plank.desktop <<'EOF'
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

echo "==> Configuring system-wide fastfetch and shell integration"
install -Dm0644 "${SCRIPT_DIR}/assets/fastfetch-config.jsonc" \
  /etc/fastfetch/config.jsonc
if ! grep -q "fastfetch" /etc/bash.bashrc 2>/dev/null; then
  echo '[[ $- == *i* ]] && fastfetch' >> /etc/bash.bashrc
fi

echo "==> Configuring Spotlight-like launcher (Albert) and autostart"
install -Dm0644 "${SCRIPT_DIR}/assets/albert.conf" \
  /etc/skel/.config/albert/albert.conf
install -Dm0644 /dev/stdin /etc/xdg/autostart/albert.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Albert Launcher
Comment=Spotlight-like keyboard launcher
Exec=albert &
OnlyShowIn=X-Cinnamon;
X-GNOME-Autostart-enabled=true
Terminal=false
NoDisplay=true
EOF
install -Dm0644 /dev/stdin /etc/skel/.config/autostart/albert.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Albert Launcher
Comment=Spotlight-like keyboard launcher
Exec=albert &
OnlyShowIn=X-Cinnamon;
X-GNOME-Autostart-enabled=true
Terminal=false
NoDisplay=true
EOF


echo "==> Setting lightweight application defaults"
install -Dm0644 /dev/stdin /etc/xdg/mimeapps.list <<'EOF'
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

update-desktop-database /usr/share/applications 2>/dev/null || true

echo "==> Applying the graphics, input, memory, and scheduling baseline"
chmod +x "${SCRIPT_DIR}/performance-tuning.sh"
"${SCRIPT_DIR}/performance-tuning.sh"

echo "==> Applying hardware-specific safe tuning"
chmod +x "${SCRIPT_DIR}/hardware-profile.sh"
"${SCRIPT_DIR}/hardware-profile.sh"

echo "==> Applying sleep, networking, update, and rollback policy"
chmod +x "${SCRIPT_DIR}/system-policy.sh"
"${SCRIPT_DIR}/system-policy.sh"
if [[ "${NEXTSTEP_SKIP_PACKAGE_INSTALL:-0}" != "1" ]]; then
  pacman -S --needed --noconfirm snap-pac
fi

echo "==> Applying the security baseline"
chmod +x "${SCRIPT_DIR}/security-hardening.sh"
"${SCRIPT_DIR}/security-hardening.sh"

echo "==> Profile installed"
echo "Reboot, then select Cinnamon from LightDM."
echo "Bluetooth, printing, Docker, USBGuard, and SSH remain disabled by default."
echo "Optional bundles are listed in ${SCRIPT_DIR}/optional-packages.txt."
echo "Initialize Android app support once with: sudo nextstep-android-setup"
