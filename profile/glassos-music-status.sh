#!/usr/bin/env bash
set -euo pipefail

if ! command -v playerctl >/dev/null 2>&1; then
  printf '{"text":"Music unavailable"}\n'
  exit 0
fi

title="$(playerctl metadata --format '{{ title }}' 2>/dev/null | head -n1 || true)"
artist="$(playerctl metadata --format '{{ artist }}' 2>/dev/null | head -n1 || true)"
status="$(playerctl status 2>/dev/null | head -n1 || true)"

if [[ -z "${title}" ]]; then
  printf '{"text":"No media"}\n'
  exit 0
fi

title="${title:0:26}"
artist="${artist:0:18}"
if [[ -n "${artist}" ]]; then
  printf '{"text":"%s - %s","class":"%s"}\n' "${artist}" "${title}" "${status,,}"
else
  printf '{"text":"%s","class":"%s"}\n' "${title}" "${status,,}"
fi
