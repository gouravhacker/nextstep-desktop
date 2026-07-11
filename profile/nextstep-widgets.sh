#!/usr/bin/env bash
set -euo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/conky/nextstep"
if [[ ! -d "${CONFIG_DIR}" ]]; then
  CONFIG_DIR=/etc/xdg/conky/nextstep
fi

command -v conky >/dev/null 2>&1 || exit 0
[[ -d "${CONFIG_DIR}" ]] || exit 0

pkill -u "$(id -u)" -f 'conky.*conky/nextstep' 2>/dev/null || true
sleep 1

for widget in left center right; do
  config="${CONFIG_DIR}/${widget}.conf"
  [[ -f "${config}" ]] || continue
  conky --daemonize --quiet --config="${config}" >/dev/null 2>&1 || true
done
