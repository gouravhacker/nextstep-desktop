#!/usr/bin/env bash
set -euo pipefail

if (( $# != 2 )); then
  echo "usage: $0 ISO_PATH OUTPUT_DIRECTORY" >&2
  exit 2
fi

iso="$(realpath "$1")"
output="$(realpath -m "$2")"
vars="$(mktemp)"
trap 'rm -f "${vars}"' EXIT

mkdir -p "${output}"
cp /usr/share/OVMF/OVMF_VARS_4M.fd "${vars}"

set +o pipefail
{
  sleep 12
  echo "screendump ${output}/uefi-12s.ppm"
  sleep 43
  echo "screendump ${output}/uefi-55s.ppm"
  sleep 95
  echo "screendump ${output}/uefi-150s.ppm"
  sleep 3
  echo quit
} | timeout --signal=TERM 180 qemu-system-x86_64 \
  -machine q35,accel=tcg \
  -cpu max \
  -smp 2 \
  -m 3072 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file="${vars}" \
  -cdrom "${iso}" \
  -boot order=d \
  -vga std \
  -display none \
  -serial "file:${output}/serial.log" \
  -monitor stdio \
  -nic none \
  -no-reboot \
  >"${output}/qemu.log" 2>&1
status=$?
set -o pipefail

if (( status != 0 && status != 124 )); then
  echo "QEMU exited with status ${status}" >&2
  exit "${status}"
fi

for image in "${output}"/*.ppm; do
  [[ -f "${image}" ]] || continue
  convert "${image}" "${image%.ppm}.png"
done
