#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0 bundle-name"
  exit 1
fi

BUNDLE="${1:-}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FILE="${SCRIPT_DIR}/optional-packages.txt"

if [[ -z "${BUNDLE}" ]]; then
  echo "Available bundles:"
  sed -n 's/^\[\(.*\)\]$/  \1/p' "${FILE}"
  exit 0
fi

mapfile -t PACKAGES < <(
  awk -v section="${BUNDLE}" '
    $0 == "[" section "]" { active=1; next }
    /^\[/ { active=0 }
    active && $0 !~ /^[[:space:]]*(#|$)/ { print }
  ' "${FILE}"
)

if (( ${#PACKAGES[@]} == 0 )); then
  echo "Unknown or empty bundle: ${BUNDLE}"
  exit 2
fi

pacman -S --needed "${PACKAGES[@]}"

if [[ "${BUNDLE}" == "app-store" ]]; then
  flatpak remote-add --if-not-exists flathub \
    https://flathub.org/repo/flathub.flatpakrepo
fi

case "${BUNDLE}" in
  familiar-desktop)
    firewall-cmd --permanent --add-service=kdeconnect 2>/dev/null || true
    firewall-cmd --reload 2>/dev/null || true
    ;;
  backup-recovery)
    systemctl enable --now cronie.service
    ;;
  security-plus)
    systemctl enable --now clamav-freshclam.service
    ;;
  virtualization)
    systemctl enable --now libvirtd.socket
    ;;
  responsive-scheduler)
    /usr/local/sbin/nextstep-scheduler adaptive
    ;;
  printing-scanning)
    systemctl enable --now cups.socket
    ;;
esac
