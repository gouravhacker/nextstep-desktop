#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${DISPLAY:-}" ]]; then
  echo "The graphical NextStep installer requires the live desktop."
  exit 1
fi

exec /usr/local/bin/nextstep-setup
