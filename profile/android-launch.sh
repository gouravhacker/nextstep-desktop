#!/usr/bin/env bash
set -euo pipefail

if [[ ! -f /var/lib/waydroid/waydroid.cfg ]]; then
  pkexec /usr/local/sbin/nextstep-android-setup
fi

if ! systemctl is-active --quiet waydroid-container.service; then
  pkexec systemctl start waydroid-container.service
fi

if [[ "${XDG_SESSION_TYPE:-x11}" == "wayland" ]]; then
  waydroid session start >/dev/null 2>&1 &
  sleep 2
  waydroid prop set persist.waydroid.multi_windows true >/dev/null 2>&1 || true
  exec waydroid show-full-ui
fi

exec cage -- sh -lc '
  waydroid session start >/dev/null 2>&1 &
  sleep 2
  waydroid prop set persist.waydroid.multi_windows true >/dev/null 2>&1 || true
  exec waydroid show-full-ui
'
