#!/usr/bin/env bash
set -euo pipefail

TITLE="NextStep Control Center"

have_schema() {
  gsettings list-schemas | grep -qx "$1"
}

set_if_available() {
  local schema="$1" key="$2" value="$3"
  have_schema "${schema}" && gsettings writable "${schema}" "${key}" 2>/dev/null | grep -qx true &&
    gsettings set "${schema}" "${key}" "${value}" || true
}

notify_done() {
  command -v notify-send >/dev/null && notify-send "${TITLE}" "$1" || true
}

apply_preset() {
  case "$1" in
    balanced)
      set_if_available org.cinnamon desktop-effects true
      set_if_available org.cinnamon desktop-effects-on-dialogs true
      set_if_available org.cinnamon desktop-effects-on-menus true
      set_if_available org.cinnamon window-effect-speed 2
      set_if_available org.cinnamon.desktop.interface enable-animations true
      set_if_available org.cinnamon.desktop.interface cursor-size 24
      set_if_available org.cinnamon.desktop.interface font-name "'Noto Sans 10'"
      set_if_available org.cinnamon.desktop.peripherals.touchpad natural-scroll true
      ;;
    performance)
      set_if_available org.cinnamon desktop-effects false
      set_if_available org.cinnamon desktop-effects-on-dialogs false
      set_if_available org.cinnamon desktop-effects-on-menus false
      set_if_available org.cinnamon.desktop.interface enable-animations false
      set_if_available org.nemo.preferences show-image-thumbnails "'never'"
      /usr/local/bin/nextstep-gaming-mode on || true
      ;;
    accessibility)
      set_if_available org.cinnamon desktop-effects false
      set_if_available org.cinnamon.desktop.interface enable-animations false
      set_if_available org.cinnamon.desktop.interface cursor-size 36
      set_if_available org.cinnamon.desktop.interface font-name "'Noto Sans 12'"
      set_if_available org.cinnamon.desktop.peripherals.touchpad natural-scroll false
      ;;
  esac
  notify_done "$(tr '[:lower:]' '[:upper:]' <<< "${1:0:1}")${1:1} preset applied"
}

choose_preset() {
  local choice
  choice="$(zenity --list --title="${TITLE}" --width=620 --height=360 \
    --text="Choose a desktop preset. You can still adjust every setting afterward." \
    --column="Preset" --column="Best for" \
    "Balanced" "Smooth effects and everyday responsiveness" \
    "Performance" "Older hardware, gaming, and maximum speed" \
    "Accessibility" "Larger pointer and text with reduced motion" 2>/dev/null)" || return
  apply_preset "${choice,,}"
}

choose_scale() {
  local scale
  scale="$(zenity --scale --title="${TITLE}" --text="Text scale (100% to 200%)" \
    --min-value=100 --max-value=200 --value=100 --step=10 2>/dev/null)" || return
  set_if_available org.cinnamon.desktop.interface text-scaling-factor \
    "$(awk -v n="${scale}" 'BEGIN { printf "%.1f", n / 100 }')"
  notify_done "Text scale set to ${scale}%"
}

choose_power() {
  local profile
  profile="$(zenity --list --title="${TITLE}" --width=520 --height=300 \
    --text="Choose a power profile." --column="Profile" --column="Behavior" \
    "balanced" "Recommended for everyday use" \
    "performance" "Maximum responsiveness and higher power use" \
    "power-saver" "Longer battery life" 2>/dev/null)" || return
  powerprofilesctl set "${profile}" &&
    notify_done "Power profile changed to ${profile}"
}

choose_priority() {
  local policy app_weight session_weight background_weight
  policy="$(zenity --list --title="${TITLE}" --width=620 --height=330 \
    --text="Choose how strongly foreground work should outrank background tasks." \
    --column="Policy" --column="Behavior" \
    "Balanced" "Fast foreground response with steady background progress" \
    "Responsive" "Maximum desktop, creative-app, and gaming responsiveness" \
    "Efficient" "More even sharing for long background jobs" 2>/dev/null)" || return

  case "${policy}" in
    Balanced)
      app_weight=1000
      session_weight=1200
      background_weight=25
      ;;
    Responsive)
      app_weight=1800
      session_weight=2000
      background_weight=10
      ;;
    Efficient)
      app_weight=700
      session_weight=900
      background_weight=75
      ;;
  esac

  install -Dm0644 /dev/stdin \
    "${HOME}/.config/systemd/user/app.slice.d/95-nextstep-user-policy.conf" <<EOF
[Slice]
CPUWeight=${app_weight}
IOWeight=${app_weight}
EOF
  install -Dm0644 /dev/stdin \
    "${HOME}/.config/systemd/user/session.slice.d/95-nextstep-user-policy.conf" <<EOF
[Slice]
CPUWeight=${session_weight}
IOWeight=${session_weight}
EOF
  install -Dm0644 /dev/stdin \
    "${HOME}/.config/systemd/user/background.slice.d/95-nextstep-user-policy.conf" <<EOF
[Slice]
CPUWeight=${background_weight}
IOWeight=${background_weight}
EOF

  systemctl --user daemon-reload
  systemctl --user set-property --runtime app.slice \
    "CPUWeight=${app_weight}" "IOWeight=${app_weight}" 2>/dev/null || true
  systemctl --user set-property --runtime session.slice \
    "CPUWeight=${session_weight}" "IOWeight=${session_weight}" 2>/dev/null || true
  systemctl --user set-property --runtime background.slice \
    "CPUWeight=${background_weight}" "IOWeight=${background_weight}" 2>/dev/null || true
  notify_done "${policy} task priority policy applied"
}

choose_scheduler() {
  local current choice output
  current="$(/usr/local/sbin/nextstep-scheduler status 2>/dev/null || printf standard)"
  choice="$(zenity --list --title="${TITLE}" --width=680 --height=330 \
    --text="Current CPU scheduler: ${current}. The adaptive option is designed for interactive and gaming workloads." \
    --column="Mode" --column="Behavior" \
    "Standard" "Linux ZEN default; smallest and most broadly compatible" \
    "Adaptive" "Install and supervise latency-aware scx_lavd scheduling" 2>/dev/null)" || return

  if [[ "${choice}" == "Adaptive" ]]; then
    if output="$(pkexec /usr/local/sbin/nextstep-scheduler adaptive 2>&1)"; then
      zenity --info --title="${TITLE}" --text="${output}"
    else
      zenity --error --title="${TITLE}" --width=560 \
        --text="${output}\n\nThe standard Linux ZEN scheduler remains active."
    fi
  else
    output="$(pkexec /usr/local/sbin/nextstep-scheduler standard 2>&1)" || true
    zenity --info --title="${TITLE}" --text="${output}"
  fi
}

open_settings() {
  local panel="${1:-}"
  if [[ -n "${panel}" ]]; then
    cinnamon-settings "${panel}" >/dev/null 2>&1 &
  else
    cinnamon-settings >/dev/null 2>&1 &
  fi
}

open_terminal() {
  local command="$1"
  if command -v gnome-terminal >/dev/null 2>&1; then
    gnome-terminal -- bash -lc "${command}"
  elif command -v xterm >/dev/null 2>&1; then
    xterm -e bash -lc "${command}"
  else
    zenity --error --title="${TITLE}" --text="No supported terminal application is installed."
    return 1
  fi
}

command -v zenity >/dev/null 2>&1 || {
  echo "Zenity is required for ${TITLE}."
  exit 1
}

while true; do
  ACTION="$(zenity --list --title="${TITLE}" --width=760 --height=570 \
    --text="Personalize your computer from one place." \
    --column="Section" --column="What you can change" \
    "Quick presets" "Balanced, performance, or accessibility setup" \
    "Appearance" "Themes, icons, wallpaper, fonts, and dark mode" \
    "Panel and menu" "Panel position, size, applets, and menu behavior" \
    "Display and scale" "Resolution, refresh rate, monitors, and text scale" \
    "Windows and effects" "Animations, focus, tiling, and workspaces" \
    "Keyboard and shortcuts" "Layouts, shortcuts, repeat rate, and accessibility" \
    "Mouse and touchpad" "Speed, natural scrolling, taps, and gestures" \
    "Sound" "Devices, volume, microphone, and system sounds" \
    "Power mode" "Balanced, performance, or battery saver" \
    "Task priority" "Balance foreground responsiveness and background throughput" \
    "CPU scheduler" "Choose standard ZEN or optional latency-aware scheduling" \
    "Gaming mode" "Pause nonessential background work and prioritize games" \
    "Default applications" "Browser, file manager, media, and file associations" \
    "Familiar features" "Phone connection, clipboard, backup, restore, gaming, and compatibility" \
    "Windows applications" "Install supported EXE and MSI programs in isolated environments" \
    "Hardware drivers" "Detect GPU hardware and install native graphics drivers" \
    "Optional app bundles" "Install development, gaming, creative, or app-store tools" \
    "Phone apps" "Initialize or launch Android applications" \
    "Updates and security" "Reversible updates, audit, firewall, and privacy" \
    "All settings" "Open the complete Cinnamon settings collection" 2>/dev/null)" || exit 0

  case "${ACTION}" in
    "Quick presets") choose_preset ;;
    "Appearance") open_settings themes ;;
    "Panel and menu") open_settings panel ;;
    "Display and scale")
      if zenity --question --title="${TITLE}" --text="Open display settings?\n\nChoose No to change only text scale."; then
        open_settings display
      else
        choose_scale
      fi
      ;;
    "Windows and effects") open_settings effects ;;
    "Keyboard and shortcuts") open_settings keyboard ;;
    "Mouse and touchpad") open_settings mouse ;;
    "Sound") open_settings sound ;;
    "Power mode") choose_power ;;
    "Task priority") choose_priority ;;
    "CPU scheduler") choose_scheduler ;;
    "Gaming mode") /usr/local/bin/nextstep-gaming-mode toggle ;;
    "Default applications") cinnamon-settings default >/dev/null 2>&1 & ;;
    "Familiar features") /usr/local/bin/nextstep-familiar-features >/dev/null 2>&1 & ;;
    "Windows applications") /usr/local/bin/nextstep-windows-apps >/dev/null 2>&1 & ;;
    "Hardware drivers") /usr/local/bin/nextstep-driver-center >/dev/null 2>&1 & ;;
    "Optional app bundles")
      BUNDLE="$(zenity --list --title="${TITLE}" --width=600 --height=350 \
        --text="Install only what you need." --column="Bundle" \
        "app-store" "office" "creator" "developer" "power-user-cli" \
        "windows-compatibility" "responsive-scheduler" "printing-scanning" "network-sharing" \
        "image-tools" "nvidia-modern" 2>/dev/null)" || continue
      open_terminal "sudo /usr/local/bin/nextstep-install-bundle '${BUNDLE}'; read -rp 'Press Enter to close...'" &
      ;;
    "Phone apps") /usr/local/bin/nextstep-android >/dev/null 2>&1 & ;;
    "Updates and security")
      CHOICE="$(zenity --list --title="${TITLE}" --width=600 --height=330 \
        --text="Maintenance actions require your password." --column="Action" \
        "Install reversible updates" "Run security audit" "Open firewall settings" \
        "Open privacy settings" 2>/dev/null)" || continue
      case "${CHOICE}" in
        "Install reversible updates") open_terminal "sudo /usr/local/sbin/nextstep-update apply; read -rp 'Press Enter to close...'" & ;;
        "Run security audit") open_terminal "sudo /usr/local/sbin/nextstep-update audit; read -rp 'Press Enter to close...'" & ;;
        "Open firewall settings") firewall-config >/dev/null 2>&1 & ;;
        "Open privacy settings") open_settings privacy ;;
      esac
      ;;
    "All settings") open_settings ;;
  esac
done
