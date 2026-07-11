#!/usr/bin/env bash
set -euo pipefail

action="${1:?Missing action}"
source_name="${2:?Missing source}"
package_name="${3:?Missing package}"

if [[ -d /run/archiso ]]; then
  echo "Live ISO mode is read-only for package changes." >&2
  exit 40
fi

case "${source_name}" in
  pacman)
    [[ "${EUID}" -eq 0 ]] || {
      echo "Administrator permission is required for pacman actions." >&2
      exit 41
    }
    case "${action}" in
      install)
        exec pacman --sync --refresh --needed --noconfirm "${package_name}"
        ;;
      remove)
        exec pacman --remove --recursive --nosave --noconfirm "${package_name}"
        ;;
      update|repair)
        exec pacman --sync --refresh --needed --noconfirm "${package_name}"
        ;;
    esac
    ;;
  flatpak)
    command -v flatpak >/dev/null 2>&1 || {
      echo "Flatpak is not installed." >&2
      exit 42
    }
    case "${action}" in
      install)
        exec flatpak install --user --assumeyes flathub "${package_name}"
        ;;
      remove)
        exec flatpak uninstall --user --assumeyes "${package_name}"
        ;;
      update|repair)
        exec flatpak update --user --assumeyes "${package_name}"
        ;;
    esac
    ;;
  aur)
    helper=""
    if command -v paru >/dev/null 2>&1; then
      helper="paru"
    elif command -v yay >/dev/null 2>&1; then
      helper="yay"
    fi
    [[ -n "${helper}" ]] || {
      echo "No supported AUR helper is installed." >&2
      exit 43
    }
    case "${action}" in
      install)
        exec "${helper}" -S --noconfirm "${package_name}"
        ;;
      remove)
        exec "${helper}" -Rns --noconfirm "${package_name}"
        ;;
      update|repair)
        exec "${helper}" -S --noconfirm "${package_name}"
        ;;
    esac
    ;;
esac

echo "Unsupported action: ${action} ${source_name}" >&2
exit 44
