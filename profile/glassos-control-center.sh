#!/usr/bin/env bash
set -euo pipefail

theme="/etc/rofi/nextstep-spotlight.rasi"

notify() {
  notify-send "GlassOS Control Center" "$1" >/dev/null 2>&1 || true
}

choose() {
  printf '%s\n' "$@" | rofi -dmenu -i -p "Control Center" -mesg "$(status_message)" -theme "${theme}"
}

wifi_state() {
  nmcli radio wifi 2>/dev/null || printf disabled
}

bluetooth_state() {
  bluetoothctl show 2>/dev/null | awk '/Powered:/ {print tolower($2)}' | head -n1
}

gaming_state() {
  /usr/local/bin/nextstep-gaming-mode status 2>/dev/null || printf inactive
}

dark_mode_state() {
  local current
  current="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || printf "'prefer-dark'")"
  if [[ "${current}" == *prefer-dark* ]]; then
    printf dark
  else
    printf light
  fi
}

volume_level() {
  wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{print int($2 * 100)}' | head -n1
}

brightness_level() {
  brightnessctl get 2>/dev/null | awk 'NR==1 {current=$1} END {if (current != "") print current}' >/tmp/glassos-brightness-current.$$ || true
  brightnessctl max 2>/dev/null | awk 'NR==1 {print $1}' >/tmp/glassos-brightness-max.$$ || true
  if [[ -s /tmp/glassos-brightness-current.$$ && -s /tmp/glassos-brightness-max.$$ ]]; then
    awk 'NR==FNR {max=$1; next} {if (max > 0) print int(($1 * 100) / max); else print "unavailable"}' \
      /tmp/glassos-brightness-max.$$ /tmp/glassos-brightness-current.$$
  else
    printf unavailable
  fi
  rm -f /tmp/glassos-brightness-current.$$ /tmp/glassos-brightness-max.$$
}

status_message() {
  local profile cpu_usage ram_line temp_line update_count
  profile="$(powerprofilesctl get 2>/dev/null || echo unavailable)"
  cpu_usage="$(grep 'cpu ' /proc/stat 2>/dev/null | awk '{print "CPU ticks: " $2 + $3 + $4 + $5}')"
  ram_line="$(free -h 2>/dev/null | awk '/Mem:/ {print "RAM: " $3 " / " $2}')"
  temp_line="$(sensors 2>/dev/null | awk '/Package id 0|Tctl|temp1/ {print "Temp: " $2; exit}' || true)"
  update_count="$(checkupdates 2>/dev/null | wc -l | tr -d ' ' || echo 0)"
  printf 'Profile: %s\n%s\n%s\n%s\nUpdates available: %s' \
    "${profile}" \
    "${cpu_usage:-CPU: unavailable}" \
    "${ram_line:-RAM: unavailable}" \
    "${temp_line:-Temp: unavailable}" \
    "${update_count}"
}

main_action="$(choose \
  "Wi-Fi: $(wifi_state)" \
  "Bluetooth: $(bluetooth_state)" \
  "Night Light: Unavailable" \
  "Airplane Mode" \
  "Volume up ($(volume_level)%)" \
  "Volume down" \
  "Mute volume" \
  "Brightness up ($(brightness_level)%)" \
  "Brightness down" \
  "Dark mode: $(dark_mode_state)" \
  "Power profile" \
  "Gaming mode: $(gaming_state)" \
  "Open App Center" \
  "Screenshot region" \
  "Lock screen" \
  "Suspend" \
  "Log out" \
  "Reboot" \
  "Shutdown")" || exit 0

case "${main_action}" in
  "Wi-Fi: enabled")
    nmcli radio wifi off && notify "Wi-Fi disabled"
    ;;
  "Wi-Fi: disabled")
    nmcli radio wifi on && notify "Wi-Fi enabled"
    ;;
  "Bluetooth: yes")
    bluetoothctl power off >/dev/null && notify "Bluetooth disabled"
    ;;
  "Bluetooth: no"|Bluetooth:*)
    bluetoothctl power on >/dev/null && notify "Bluetooth enabled"
    ;;
  "Night Light: Unavailable")
    notify "Night Light is unavailable in this build"
    ;;
  "Airplane Mode")
    if [[ "$(nmcli radio all 2>/dev/null | tail -n1)" == "enabled" ]]; then
      nmcli radio all off && notify "Airplane mode enabled"
    else
      nmcli radio all on && notify "Airplane mode disabled"
    fi
    ;;
  "Volume up ("*)
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+ && notify "Volume increased"
    ;;
  "Volume down")
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- && notify "Volume decreased"
    ;;
  "Mute volume")
    wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle && notify "Volume mute toggled"
    ;;
  "Brightness up ("*)
    brightnessctl set +10% >/dev/null && notify "Brightness increased"
    ;;
  "Brightness down")
    brightnessctl set 10%- >/dev/null && notify "Brightness decreased"
    ;;
  "Dark mode: dark")
    gsettings set org.gnome.desktop.interface color-scheme 'default' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme 'WhiteSur-Light' 2>/dev/null || true
    /usr/local/bin/glassos-apply-session-theme >/dev/null 2>&1 || true
    notify "Light mode enabled"
    ;;
  "Dark mode: light")
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme 'WhiteSur-Dark' 2>/dev/null || true
    /usr/local/bin/glassos-apply-session-theme >/dev/null 2>&1 || true
    notify "Dark mode enabled"
    ;;
  "Power profile")
    profile="$(printf '%s\n' balanced performance power-saver | rofi -dmenu -i -p 'Power Profile' -theme "${theme}")" || exit 0
    [[ -n "${profile}" ]] || exit 0
    powerprofilesctl set "${profile}" && notify "Power profile set to ${profile}"
    ;;
  "Gaming mode: active"|"Gaming mode: inactive")
    /usr/local/bin/nextstep-gaming-mode toggle >/dev/null 2>&1 || true
    notify "Gaming mode toggled"
    ;;
  "Open App Center")
    /usr/local/bin/glassos-open-app-center >/dev/null 2>&1 &
    ;;
  "Screenshot region")
    grim -g "$(slurp)" - | wl-copy && notify "Screenshot copied to clipboard"
    ;;
  "Lock screen")
    loginctl lock-session
    ;;
  Suspend)
    systemctl suspend
    ;;
  "Log out")
    hyprctl dispatch exit
    ;;
  Reboot)
    systemctl reboot
    ;;
  Shutdown)
    systemctl poweroff
    ;;
esac
