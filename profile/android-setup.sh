#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

BINDER_READY=0
for module in binder_linux rust_binder; do
  if modinfo "${module}" >/dev/null 2>&1; then
    if modprobe "${module}" 2>/dev/null; then
      BINDER_READY=1
      break
    fi
  fi
done
if [[ "${BINDER_READY}" -eq 0 ]] &&
  ! grep -q binder /proc/filesystems 2>/dev/null; then
  echo "The running kernel does not expose an Android Binder interface."
  echo "Boot the Linux ZEN kernel installed by this OS, then run this setup again."
  exit 1
fi

GPU_INFO="$(lspci 2>/dev/null | grep -Ei 'VGA|3D|Display' || true)"
echo "Detected graphics:"
echo "${GPU_INFO}"

echo "==> Initializing the Android container image"
waydroid init

if grep -qi NVIDIA <<<"${GPU_INFO}" && ! grep -qiE 'Intel|AMD|ATI' <<<"${GPU_INFO}"; then
  echo "==> Applying the NVIDIA-compatible software-rendering profile"
  python - /var/lib/waydroid/waydroid.cfg <<'PY'
import configparser
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
config = configparser.ConfigParser(interpolation=None, strict=False)
config.optionxform = str
if path.exists():
    config.read(path)
if not config.has_section("properties"):
    config.add_section("properties")
config.set("properties", "ro.hardware.gralloc", "default")
config.set("properties", "ro.hardware.egl", "swiftshader")
with path.open("w", encoding="utf-8") as stream:
    config.write(stream, space_around_delimiters=False)
PY
fi

echo "==> Enabling the Waydroid container"
systemctl enable --now waydroid-container.service

echo "==> Configuring firewall access for the container interface"
if firewall-cmd --state >/dev/null 2>&1; then
  firewall-cmd --permanent --zone=trusted --add-interface=waydroid0 || true
  firewall-cmd --permanent --zone=trusted --add-port=53/udp || true
  firewall-cmd --permanent --zone=trusted --add-port=67/udp || true
  firewall-cmd --permanent --zone=trusted --add-forward || true
  firewall-cmd --reload
else
  firewall-offline-cmd --zone=trusted --add-interface=waydroid0 || true
  firewall-offline-cmd --zone=trusted --add-port=53/udp || true
  firewall-offline-cmd --zone=trusted --add-port=67/udp || true
  firewall-offline-cmd --zone=trusted --add-forward || true
fi

cat <<'EOF'

Android container setup complete.

Launch:
  nextstep-android

Install an APK:
  waydroid app install /path/to/application.apk

This uses a Linux container and host kernel. It is not CPU emulation.
Applications using supported x86 or universal Android packages run directly in
the host-kernel container. ARM-only packages require architecture translation.
EOF
