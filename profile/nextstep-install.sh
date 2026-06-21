#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${DISPLAY:-}" ]]; then
  echo "Start the Cinnamon live desktop, then open Install NextStep Desktop."
  exit 1
fi

exec /usr/local/bin/nextstep-setup
