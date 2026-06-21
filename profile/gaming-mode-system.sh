#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run through pkexec or sudo."
  exit 1
fi

STATE_DIR="/run/nextstep-gaming-mode"
ACTION="${1:-status}"
mkdir -p "${STATE_DIR}"

case "${ACTION}" in
  on)
    if [[ ! -e "${STATE_DIR}/active" ]]; then
      powerprofilesctl get > "${STATE_DIR}/power-profile" 2>/dev/null || true
      for unit in nextstep-update-download.timer snapper-cleanup.timer fstrim.timer; do
        systemctl is-active --quiet "${unit}" && touch "${STATE_DIR}/${unit}.was-active" || true
      done
      touch "${STATE_DIR}/active"
    fi
    powerprofilesctl set performance 2>/dev/null || true
    /usr/local/sbin/nextstep-scheduler performance 2>/dev/null || true
    systemctl stop nextstep-update-download.timer 2>/dev/null || true
    systemctl stop snapper-cleanup.timer 2>/dev/null || true
    systemctl stop fstrim.timer 2>/dev/null || true
    ;;
  off)
    if [[ -s "${STATE_DIR}/power-profile" ]]; then
      powerprofilesctl set "$(cat "${STATE_DIR}/power-profile")" 2>/dev/null || true
    fi
    /usr/local/sbin/nextstep-scheduler balanced 2>/dev/null || true
    for unit in nextstep-update-download.timer snapper-cleanup.timer fstrim.timer; do
      [[ -e "${STATE_DIR}/${unit}.was-active" ]] && systemctl start "${unit}" 2>/dev/null || true
    done
    rm -rf "${STATE_DIR}"
    ;;
  status)
    [[ -e "${STATE_DIR}/active" ]] && echo active || echo inactive
    ;;
  *)
    echo "Usage: $0 {on|off|status}"
    exit 2
    ;;
esac
