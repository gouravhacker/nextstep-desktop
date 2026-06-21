#!/usr/bin/env bash
set -euo pipefail

TITLE="Familiar Features"

open_terminal() {
  local command="$1"
  gnome-terminal -- bash -lc "${command}" >/dev/null 2>&1 &
}

install_bundle() {
  local bundle="$1"
  open_terminal "sudo /usr/local/bin/nextstep-install-bundle '${bundle}'; read -rp 'Press Enter to close...'"
}

launch_or_offer() {
  local command="$1" bundle="$2" description="$3"
  if command -v "${command%% *}" >/dev/null 2>&1; then
    bash -lc "${command}" >/dev/null 2>&1 &
  elif zenity --question --title="${TITLE}" \
    --text="${description} is not installed.\n\nInstall its feature bundle now?"; then
    install_bundle "${bundle}"
  fi
}

while true; do
  FEATURE="$(zenity --list --title="${TITLE}" --width=820 --height=620 \
    --text="Familiar workflows implemented with open-source Linux components." \
    --column="Feature" --column="Linux implementation" \
    "Search and Start" "Cinnamon menu, application search, recent files, and favorites" \
    "Snap and multitask" "Edge snapping, keyboard tiling, task switcher, and workspaces" \
    "Clipboard history" "CopyQ searchable clipboard manager" \
    "Phone connection" "KDE Connect notifications, files, clipboard, and remote input" \
    "Task Manager" "Processes, performance, resources, and startup applications" \
    "Storage cleanup" "Disk usage analyzer, removable drives, and storage tools" \
    "File backup" "Encrypted scheduled personal-file backups" \
    "System restore" "Btrfs/Snapper restore points and Timeshift GUI" \
    "Threat protection" "Firewall, AppArmor, auditing, ClamAV, and security audit" \
    "App store" "Flatpak with Flathub plus signed Arch repositories" \
    "Windows application support" "Wine compatibility layer for supported applications" \
    "Sandbox and virtual machines" "KVM/QEMU and virt-manager isolated virtual machines" \
    "Remote desktop" "Remmina clients for RDP, VNC, and SSH" \
    "Gaming mode" "Steam, GameMode, Gamescope, and MangoHud" \
    "Printing and scanning" "CUPS, printer setup, SANE, and document scanning" \
    "Network sharing" "SMB file access and opt-in folder sharing" \
    "Accessibility" "Screen reader, on-screen keyboard, magnifier, contrast, and text scale" \
    "Project and connect display" "Cinnamon display layout and wireless/network tools" \
    "Optional office apps" "LibreOffice and Thunderbird" 2>/dev/null)" || exit 0

  case "${FEATURE}" in
    "Search and Start") cinnamon-menu-editor >/dev/null 2>&1 & ;;
    "Snap and multitask") cinnamon-settings windows >/dev/null 2>&1 & ;;
    "Clipboard history") launch_or_offer "copyq" familiar-desktop "Clipboard history" ;;
    "Phone connection") launch_or_offer "kdeconnect-app" familiar-desktop "Phone connection" ;;
    "Task Manager") launch_or_offer "gnome-system-monitor" familiar-desktop "Task Manager" ;;
    "Storage cleanup") launch_or_offer "baobab" familiar-desktop "Storage cleanup" ;;
    "File backup") launch_or_offer "deja-dup" backup-recovery "File backup" ;;
    "System restore") launch_or_offer "timeshift-launcher" backup-recovery "System restore" ;;
    "Threat protection")
      if command -v clamtk >/dev/null 2>&1; then
        clamtk >/dev/null 2>&1 &
      else
        install_bundle security-plus
      fi
      ;;
    "App store") launch_or_offer "gnome-software" app-store "App store" ;;
    "Windows application support") /usr/local/bin/nextstep-windows-apps >/dev/null 2>&1 & ;;
    "Sandbox and virtual machines") launch_or_offer "virt-manager" virtualization "Virtual machines" ;;
    "Remote desktop") launch_or_offer "remmina" remote-desktop "Remote desktop" ;;
    "Gaming mode")
      /usr/local/bin/nextstep-gaming-mode toggle
      if ! command -v steam >/dev/null 2>&1 &&
        zenity --question --title="${TITLE}" --text="Gaming Mode was toggled.\n\nInstall Steam, Gamescope, and MangoHud too?"; then
        install_bundle gaming
      fi
      ;;
    "Printing and scanning") install_bundle printing-scanning ;;
    "Network sharing") install_bundle network-sharing ;;
    "Accessibility") install_bundle accessibility ;;
    "Project and connect display") cinnamon-settings display >/dev/null 2>&1 & ;;
    "Optional office apps") install_bundle office ;;
  esac
done
