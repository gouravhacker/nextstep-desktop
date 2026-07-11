#!/usr/bin/env bash
set -euo pipefail

if (( $# < 2 || $# > 3 )); then
  echo "usage: $0 OUTPUT_PNG WIDTHxHEIGHT [local|cloud]" >&2
  exit 2
fi

output="$(realpath -m "$1")"
geometry="$2"
mode="${3:-local}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
runner="${root}/tests/gtk-preview-runner.py"
target="${root}/profile/nextstep-local-ai.py"

case "${geometry}" in
  *x*) ;;
  *)
    echo "WIDTHxHEIGHT must use a value such as 1024x768" >&2
    exit 2
    ;;
esac
case "${mode}" in
  local|cloud) ;;
  *)
    echo "preview mode must be local or cloud" >&2
    exit 2
    ;;
esac

mkdir -p "$(dirname "${output}")"
xvfb-run -a -s "-screen 0 ${geometry}x24" \
  bash -c '
    python3 "$1" "$2" LocalAIApp "$3" &
    app_pid=$!
    cleanup() {
      kill "${app_pid}" 2>/dev/null || true
      wait "${app_pid}" 2>/dev/null || true
    }
    trap cleanup EXIT
    sleep 3
    import -window root "$4"
  ' _ "${runner}" "${target}" "${mode}" "${output}"
