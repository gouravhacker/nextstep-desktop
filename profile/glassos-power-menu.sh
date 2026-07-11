#!/usr/bin/env bash
set -euo pipefail

theme="/etc/rofi/nextstep-spotlight.rasi"
warning=""

if [[ -d /run/archiso ]]; then
  warning="You are running from a live ISO. Unsaved changes will be lost."
fi

choose() {
  printf '%s\n' \
    "Lock" \
    "Logout" \
    "Suspend" \
    "Restart" \
    "Shutdown" \
    "Cancel" |
    rofi -dmenu -i -p "Power" -mesg "${warning}" -theme "${theme}"
}

notify_error() {
  notify-send "GlassOS Power" "$1" >/dev/null 2>&1 || true
}

action="$(choose)" || exit 0

case "${action}" in
  Lock)
    if loginctl lock-session >/dev/null 2>&1; then
      exit 0
    fi
    notify_error "Lock screen is not installed or not available."
    ;;
  Logout)
    hyprctl dispatch exit
    ;;
  Suspend)
    systemctl suspend
    ;;
  Restart)
    systemctl reboot
    ;;
  Shutdown)
    systemctl poweroff
    ;;
  *)
    exit 0
    ;;
esac
