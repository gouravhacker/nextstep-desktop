#!/usr/bin/env bash
set -euo pipefail

TITLE="Windows Apps"
PREFIX_ROOT="${XDG_DATA_HOME:-${HOME}/.local/share}/nextstep-wine"
mkdir -p "${PREFIX_ROOT}"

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

ensure_runtime() {
  if ! command -v wine >/dev/null 2>&1; then
    if zenity --question --title="${TITLE}" \
      --text="The Windows compatibility runtime is not installed.\n\nInstall Wine Staging, Winetricks, DirectX translation libraries, and Lutris now?"; then
      open_terminal "sudo /usr/local/bin/nextstep-install-bundle windows-compatibility; read -rp 'Press Enter to close...'"
    fi
    return 1
  fi
}

safe_name() {
  basename "$1" | sed -E 's/\.[^.]+$//; s/[^[:alnum:]._-]+/-/g'
}

looks_like_driver() {
  local name
  name="$(basename "$1" | tr '[:upper:]' '[:lower:]')"
  [[ "${name}" =~ (driver|geforce|nvidia|radeon|adrenalin|chipset|firmware|bios) ]]
}

show_compatibility_status() {
  local wine_status vulkan_status
  wine_status="$(wine --version 2>/dev/null || echo "not installed")"
  if vulkaninfo --summary >/dev/null 2>&1; then
    vulkan_status="available"
  else
    vulkan_status="not detected"
  fi
  zenity --info --title="${TITLE}" --width=590 \
    --text="Windows application runtime: ${wine_status}\nVulkan acceleration: ${vulkan_status}\nApplication environments: ${PREFIX_ROOT}\n\nWin32 and Win64 desktop applications are handled through Wine Staging. DirectX calls use DXVK or VKD3D when supported. Hardware drivers are handled by the native Linux driver center."
}

install_file() {
  local file="${1:-}"
  if [[ -z "${file}" ]]; then
    file="$(zenity --file-selection --title="Choose a Windows installer" \
      --file-filter="Windows installers | *.exe *.EXE *.msi *.MSI" 2>/dev/null)" || return
  fi

  ensure_runtime || return
  if looks_like_driver "${file}"; then
    if zenity --question --title="${TITLE}" \
      --ok-label="Open Hardware Drivers" --cancel-label="Cancel" \
      --text="$(basename "${file}") appears to be a Windows hardware or firmware installer.\n\nLinux uses native kernel drivers so the device remains secure and updateable. Open the Hardware Drivers tool instead?"; then
      nextstep-driver-center >/dev/null 2>&1 &
    fi
    return
  fi
  local name prefix
  name="$(safe_name "${file}")"
  prefix="${PREFIX_ROOT}/${name}"
  mkdir -p "${prefix}"

  if zenity --question --title="${TITLE}" \
    --ok-label="Install" --cancel-label="Cancel" \
    --text="Install $(basename "${file}") in its own separate compatibility environment?\n\nOnly continue if you trust this file. Wine applications can access your user files. Windows drivers, antivirus, kernel tools, Microsoft Store/UWP packages, and some anti-cheat systems are not supported."; then
    if [[ "${file,,}" == *.msi ]]; then
      open_terminal "WINEPREFIX=$(printf '%q' "${prefix}") WINEARCH=win64 wineboot -u; WINEPREFIX=$(printf '%q' "${prefix}") winetricks -q dxvk vkd3d; WINEPREFIX=$(printf '%q' "${prefix}") wine msiexec /i $(printf '%q' "${file}"); read -rp 'Press Enter to close...'"
    else
      open_terminal "WINEPREFIX=$(printf '%q' "${prefix}") WINEARCH=win64 wineboot -u; WINEPREFIX=$(printf '%q' "${prefix}") winetricks -q dxvk vkd3d; WINEPREFIX=$(printf '%q' "${prefix}") wine $(printf '%q' "${file}"); read -rp 'Press Enter to close...'"
    fi
  fi
}

if [[ $# -gt 0 ]]; then
  install_file "$1"
  exit 0
fi

while true; do
  ACTION="$(zenity --list --title="${TITLE}" --width=720 --height=440 \
    --text="Install Win32 and Win64 applications in isolated compatibility environments." \
    --column="Action" --column="Purpose" \
    "Install EXE or MSI" "Create a separate compatibility environment and run an installer" \
    "Open Lutris" "Manage Windows games and application launchers" \
    "Wine settings" "Configure the default compatibility environment" \
    "Browse installed environments" "Open the folder containing isolated applications" \
    "Install full compatibility runtime" "Wine Staging, Winetricks, DirectX support, and Lutris" \
    "Compatibility status" "Check Wine and Vulkan acceleration" \
    "Compatibility guide" "Show supported application categories" 2>/dev/null)" || exit 0

  case "${ACTION}" in
    "Install EXE or MSI") install_file ;;
    "Open Lutris")
      ensure_runtime || continue
      lutris >/dev/null 2>&1 &
      ;;
    "Wine settings")
      ensure_runtime || continue
      winecfg >/dev/null 2>&1 &
      ;;
    "Browse installed environments") xdg-open "${PREFIX_ROOT}" >/dev/null 2>&1 & ;;
    "Install full compatibility runtime")
      open_terminal "sudo /usr/local/bin/nextstep-install-bundle windows-compatibility; read -rp 'Press Enter to close...'"
      ;;
    "Compatibility status") show_compatibility_status ;;
    "Compatibility guide")
      zenity --info --title="${TITLE}" --width=560 \
        --text="Many Win32 and Win64 desktop applications and games work through Wine, DXVK, or VKD3D. Each installer gets a separate environment for easier recovery.\n\nWindows kernel drivers, Microsoft Store/UWP packages, low-level antivirus, firmware flashers, and kernel anti-cheat require Windows kernel services. NextStep redirects hardware setup to native Linux drivers."
      ;;
  esac
done
