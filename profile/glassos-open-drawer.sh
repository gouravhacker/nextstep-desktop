#!/usr/bin/env bash
set -euo pipefail

if [[ -x /usr/local/bin/glassos-launcher ]]; then
  exec /usr/local/bin/glassos-launcher --show
fi

if command -v rofi >/dev/null 2>&1; then
  exec rofi -show drun \
    -show-icons \
    -theme /etc/rofi/nextstep-spotlight.rasi
fi

notify-send "GlassOS Drawer" "The application drawer is unavailable." >/dev/null 2>&1 || true
