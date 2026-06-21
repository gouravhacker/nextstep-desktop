#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

echo "==> Configuring responsive memory behavior"
install -Dm0644 /dev/stdin /etc/sysctl.d/91-nextstep-performance.conf <<'EOF'
vm.swappiness = 100
vm.vfs_cache_pressure = 75
vm.dirty_background_bytes = 33554432
vm.dirty_bytes = 134217728
vm.page-cluster = 0
vm.max_map_count = 2147483642
fs.inotify.max_user_watches = 1048576
fs.inotify.max_user_instances = 1024
kernel.sched_autogroup_enabled = 1
EOF

echo "==> Configuring zram"
install -Dm0644 /dev/stdin /etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = min(ram / 3, 8192)
compression-algorithm = lz4
swap-priority = 100
EOF

echo "==> Installing adaptive task priorities"
chmod +x /opt/nextstep-os/smart-priority.sh
/opt/nextstep-os/smart-priority.sh
chmod +x /opt/nextstep-os/scheduler-control.sh
/opt/nextstep-os/scheduler-control.sh install

echo "==> Applying Cinnamon rendering and input defaults"
install -Dm0644 /opt/nextstep-os/zz-nextstep-cinnamon.gschema.override \
  /usr/share/glib-2.0/schemas/zz-nextstep-cinnamon.gschema.override
glib-compile-schemas /usr/share/glib-2.0/schemas

echo "==> Setting graphics environment defaults"
install -Dm0644 /dev/stdin /etc/environment.d/90-nextstep-graphics.conf <<'EOF'
QT_AUTO_SCREEN_SCALE_FACTOR=1
SDL_VIDEODRIVER=wayland,x11
MESA_SHADER_CACHE_MAX_SIZE=2G
__GL_SHADER_DISK_CACHE=1
EOF

echo "==> Configuring GameMode for low-latency foreground work"
install -Dm0644 /dev/stdin /etc/gamemode.ini <<'EOF'
[general]
renice=10
softrealtime=auto
inhibit_screensaver=1

[custom]
start=notify-send "GameMode" "Foreground performance optimization active"
end=notify-send "GameMode" "Foreground performance optimization ended"
EOF

echo "==> Enabling low-latency services"
systemctl enable irqbalance.service
systemctl enable systemd-oomd.service
systemctl enable power-profiles-daemon.service

echo "==> Applying kernel and service settings"
sysctl --system
systemctl daemon-reload

cat <<'EOF'

Performance baseline applied:
- Muffin GPU compositing remains active for consistent VSync.
- Fullscreen windows bypass the compositor where supported to reduce latency.
- Animations use a consistent fast Cinnamon profile.
- Touchpad uses libinput two-finger natural scrolling and adaptive input.
- zram reduces stalls under memory pressure without making the desktop session
  an early systemd-oomd kill target.
- user sessions and app scopes outrank maintenance CPU and I/O work.
- memory pressure reclaims background work before the desktop session.
- audio services receive dedicated scheduling weight for fewer dropouts.
- RealtimeKit grants controlled real-time priority to eligible audio clients.
- shader caches reduce compilation stutter on repeat launches.
- GTK selects its supported renderer automatically instead of being forced to
  a backend that may be unsuitable for a specific GPU or toolkit version.

Hardware-specific GPU drivers are still selected by the installed hardware.
EOF
