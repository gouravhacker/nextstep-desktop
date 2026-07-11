#!/usr/bin/env bash
set -euo pipefail

if pgrep -u "$(id -u)" -f 'conky.*conky/nextstep' >/dev/null 2>&1; then
  pkill -u "$(id -u)" -f 'conky.*conky/nextstep' >/dev/null 2>&1 || true
  exit 0
fi

exec /usr/local/bin/nextstep-widgets
