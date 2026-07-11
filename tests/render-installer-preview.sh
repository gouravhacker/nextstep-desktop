#!/usr/bin/env bash
set -euo pipefail

if (( $# < 1 || $# > 2 )); then
  echo "usage: $0 OUTPUT_PNG [WIDTHxHEIGHT]" >&2
  exit 2
fi

output="$(realpath -m "$1")"
geometry="${2:-1280x800}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
runner="${root}/tests/gtk-preview-runner.py"
target="${root}/profile/nextstep-setup.py"
fixtures="${root}/tests/fixtures"

case "${geometry}" in
  *x*) ;;
  *)
    echo "WIDTHxHEIGHT must use a value such as 1280x800" >&2
    exit 2
    ;;
esac

mkdir -p "$(dirname "${output}")"
xvfb-run -a -s "-screen 0 ${geometry}x24" \
  bash -c '
    PATH="$1:${PATH}" python3 "$2" "$3" App &
    app_pid=$!
    cleanup() {
      kill "${app_pid}" 2>/dev/null || true
      wait "${app_pid}" 2>/dev/null || true
    }
    trap cleanup EXIT
    sleep 3
    import -window root "$4"
  ' _ "${fixtures}" "${runner}" "${target}" "${output}"
