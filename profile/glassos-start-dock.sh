#!/usr/bin/env bash
set -euo pipefail

exec /usr/bin/waybar \
  --config /etc/xdg/waybar/glassos-dock.jsonc \
  --style /etc/xdg/waybar/glassos-dock.css
