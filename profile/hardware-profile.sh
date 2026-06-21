#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

echo "==> Detecting hardware"
GPU_INFO="$(lspci -nnk 2>/dev/null | grep -EA3 'VGA|3D|Display' || true)"
CPU_VENDOR="$(lscpu 2>/dev/null | awk -F: '/Vendor ID/{gsub(/^[ \t]+/, "", $2); print $2}')"
RAM_KIB="$(awk '/MemTotal/{print $2}' /proc/meminfo)"
IS_LAPTOP=false
[[ -d /sys/class/power_supply/BAT0 || -d /sys/class/power_supply/BAT1 ]] && IS_LAPTOP=true

printf '%s\n' "${GPU_INFO}" > /var/lib/nextstep-os-gpu.txt

echo "==> Selecting safe open graphics stack"
if grep -qi 'Intel' <<<"${GPU_INFO}"; then
  pacman -S --needed --noconfirm \
    mesa lib32-mesa vulkan-intel lib32-vulkan-intel intel-media-driver
fi
if grep -qiE 'AMD|ATI' <<<"${GPU_INFO}"; then
  pacman -S --needed --noconfirm \
    mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon
fi
if grep -qi 'NVIDIA' <<<"${GPU_INFO}"; then
  pacman -S --needed --noconfirm mesa lib32-mesa vulkan-nouveau
  echo "NVIDIA detected. Nouveau remains the safe universal default."
  echo "Modern NVIDIA owners may explicitly install the optional nvidia-modern bundle."
fi

echo "==> Configuring CPU and power support"
if [[ "${CPU_VENDOR}" == "GenuineIntel" ]]; then
  systemctl enable thermald.service 2>/dev/null || true
fi
systemctl enable switcheroo-control.service 2>/dev/null || true
systemctl enable power-profiles-daemon.service

if ${IS_LAPTOP}; then
  powerprofilesctl set balanced 2>/dev/null || true
else
  powerprofilesctl set performance 2>/dev/null || true
fi

echo "==> Reducing effects on memory-constrained systems"
if (( RAM_KIB < 4000000 )); then
  install -Dm0644 /dev/stdin /usr/share/glib-2.0/schemas/99-nextstep-low-memory.gschema.override <<'EOF'
[org.cinnamon]
desktop-effects-on-dialogs=false
desktop-effects-on-menus=false
startup-animation=false
EOF
  glib-compile-schemas /usr/share/glib-2.0/schemas
fi

echo "Hardware profile applied."
