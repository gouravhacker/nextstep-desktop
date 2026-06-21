#!/usr/bin/env bash
set -euo pipefail

parts_dir="${1:-.}"
output="${2:-NextStep-Desktop-2026.06.15-r8-UEFI-x86_64.iso}"
expected="ae357550b3f6c7b637c687ae34d4e75d51b4ae8b86f6c11de2cae1c18cc61df5"
pattern="NextStep-Desktop-2026.06.15-r8-UEFI-x86_64.iso.part"

mapfile -t parts < <(find "${parts_dir}" -maxdepth 1 -type f \
  -name "${pattern}*" -print | sort)

if [[ "${#parts[@]}" -ne 3 ]]; then
  echo "Expected 3 numbered ISO parts; found ${#parts[@]}." >&2
  exit 1
fi

cat "${parts[@]}" > "${output}"
actual="$(sha256sum "${output}" | awk '{print $1}')"
if [[ "${actual}" != "${expected}" ]]; then
  rm -f -- "${output}"
  echo "ISO verification failed. The reconstructed file was removed." >&2
  exit 1
fi

echo "ISO verification passed: ${output}"
