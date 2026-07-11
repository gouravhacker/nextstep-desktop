#!/usr/bin/env bash
set -euo pipefail

state_dir="${XDG_STATE_HOME:-${HOME}/.local/state}/nextstep-os/gaming"

if [[ -e "${state_dir}/active" ]]; then
  printf '{"text":"Gaming","class":"gaming"}\n'
  exit 0
fi

if command -v powerprofilesctl >/dev/null 2>&1; then
  case "$(powerprofilesctl get 2>/dev/null || true)" in
    performance) printf '{"text":"Performance","class":"performance"}\n' ;;
    power-saver) printf '{"text":"Battery","class":"battery"}\n' ;;
    *) printf '{"text":"Balanced","class":"balanced"}\n' ;;
  esac
  exit 0
fi

printf '{"text":"Balanced","class":"balanced"}\n'
