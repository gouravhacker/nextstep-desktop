#!/usr/bin/env bash
set -euo pipefail

TITLE="Hardware Drivers"
GPU_INFO="$(lspci -nnk 2>/dev/null | grep -EA3 'VGA|3D|Display' || true)"

open_terminal() {
  local command="$1"
  if command -v gnome-terminal >/dev/null 2>&1; then
    gnome-terminal -- bash -lc "${command}" >/dev/null 2>&1 &
  elif command -v xterm >/dev/null 2>&1; then
    xterm -e bash -lc "${command}" >/dev/null 2>&1 &
  else
    zenity --error --title="${TITLE}" --text="No supported terminal application is installed."
    return 1
  fi
}

SUMMARY="${GPU_INFO:-No display adapter was detected.}"
ACTION="$(zenity --list --title="${TITLE}" --width=760 --height=470 \
  --text="Detected graphics hardware:\n${SUMMARY}\n\nLinux hardware requires native Linux drivers. Windows driver installers cannot be used." \
  --column="Action" --column="Purpose" \
  "Install recommended driver" "Install the matching Mesa/Vulkan stack for detected hardware" \
  "Modern NVIDIA driver" "Install NVIDIA open kernel modules for supported modern GPUs" \
  "Update device firmware" "Use fwupd for supported system and peripheral firmware" \
  "Graphics diagnostics" "Show OpenGL, Vulkan, kernel driver, and GPU information" \
  "Driver safety information" "Explain why Windows graphics drivers cannot be installed" 2>/dev/null)" || exit 0

case "${ACTION}" in
  "Install recommended driver")
    if grep -qi 'NVIDIA' <<<"${GPU_INFO}"; then
      zenity --question --title="${TITLE}" \
        --text="NVIDIA hardware detected.\n\nUse the modern NVIDIA driver only for supported Turing-generation or newer hardware. Older GPUs should keep Nouveau or use the correct legacy package." &&
        open_terminal "sudo /usr/local/bin/nextstep-install-bundle nvidia-modern; read -rp 'Reboot is required. Press Enter to close...'"
    elif grep -qiE 'AMD|ATI' <<<"${GPU_INFO}"; then
      open_terminal "sudo pacman -S --needed mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon libva-utils; read -rp 'Press Enter to close...'"
    elif grep -qi 'Intel' <<<"${GPU_INFO}"; then
      open_terminal "sudo pacman -S --needed mesa lib32-mesa vulkan-intel lib32-vulkan-intel intel-media-driver libva-utils; read -rp 'Press Enter to close...'"
    else
      zenity --warning --title="${TITLE}" --text="No supported GPU vendor was identified automatically."
    fi
    ;;
  "Modern NVIDIA driver")
    zenity --question --title="${TITLE}" \
      --text="Install only on supported modern NVIDIA hardware. This replaces the Nouveau userspace path and requires a reboot.\n\nContinue?" &&
      open_terminal "sudo /usr/local/bin/nextstep-install-bundle nvidia-modern; read -rp 'Reboot is required. Press Enter to close...'"
    ;;
  "Update device firmware") open_terminal "sudo fwupdmgr refresh --force; sudo fwupdmgr get-updates; sudo fwupdmgr update; read -rp 'Press Enter to close...'" ;;
  "Graphics diagnostics") open_terminal "inxi -Gxx; printf '\\nOpenGL:\\n'; glxinfo -B; printf '\\nVulkan:\\n'; vulkaninfo --summary; read -rp 'Press Enter to close...'" ;;
  "Driver safety information")
    zenity --info --title="${TITLE}" --width=560 \
      --text="Windows graphics drivers contain Windows kernel modules and cannot control hardware from a Linux kernel. Attempting to install them through Wine will not work and may run an untrusted installer.\n\nThis system uses native Mesa, Vulkan, Intel, AMD, Nouveau, or NVIDIA Linux packages. Windows applications then access the GPU through Vulkan/OpenGL translation such as DXVK and VKD3D."
    ;;
esac
