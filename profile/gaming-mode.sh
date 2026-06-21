#!/usr/bin/env bash
set -euo pipefail

STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/nextstep-os/gaming"
SYSTEM_HELPER="/usr/local/sbin/nextstep-gaming-mode-system"
ACTION="${1:-toggle}"
mkdir -p "${STATE_DIR}"

get_setting() {
  gsettings get "$1" "$2" 2>/dev/null || true
}

set_setting() {
  gsettings writable "$1" "$2" 2>/dev/null | grep -qx true &&
    gsettings set "$1" "$2" "$3" || true
}

enable_mode() {
  if [[ ! -e "${STATE_DIR}/active" ]]; then
    get_setting org.cinnamon desktop-effects > "${STATE_DIR}/desktop-effects"
    get_setting org.cinnamon.desktop.interface enable-animations > "${STATE_DIR}/animations"
    get_setting org.cinnamon.muffin unredirect-fullscreen-windows > "${STATE_DIR}/unredirect"
  fi

  pkexec "${SYSTEM_HELPER}" on
  set_setting org.cinnamon desktop-effects false
  set_setting org.cinnamon.desktop.interface enable-animations false
  set_setting org.cinnamon.muffin unredirect-fullscreen-windows true
  touch "${STATE_DIR}/active"
  notify-send "Gaming Mode" "Performance mode enabled. Security protections remain active." 2>/dev/null || true
}

disable_mode() {
  pkexec "${SYSTEM_HELPER}" off
  [[ -s "${STATE_DIR}/desktop-effects" ]] &&
    set_setting org.cinnamon desktop-effects "$(cat "${STATE_DIR}/desktop-effects")"
  [[ -s "${STATE_DIR}/animations" ]] &&
    set_setting org.cinnamon.desktop.interface enable-animations "$(cat "${STATE_DIR}/animations")"
  [[ -s "${STATE_DIR}/unredirect" ]] &&
    set_setting org.cinnamon.muffin unredirect-fullscreen-windows "$(cat "${STATE_DIR}/unredirect")"
  rm -rf "${STATE_DIR}"
  notify-send "Gaming Mode" "Normal desktop behavior restored." 2>/dev/null || true
}

case "${ACTION}" in
  on) enable_mode ;;
  off) disable_mode ;;
  toggle)
    if [[ -e "${STATE_DIR}/active" ]]; then disable_mode; else enable_mode; fi
    ;;
  run)
    shift
    (( $# > 0 )) || { echo "Usage: $0 run command [arguments...]"; exit 2; }
    enable_mode
    trap disable_mode EXIT INT TERM
    if command -v gamemoderun >/dev/null 2>&1; then
      gamemoderun "$@"
    else
      "$@"
    fi
    ;;
  status)
    [[ -e "${STATE_DIR}/active" ]] && echo active || echo inactive
    ;;
  *)
    echo "Usage: $0 {on|off|toggle|status|run command...}"
    exit 2
    ;;
esac
