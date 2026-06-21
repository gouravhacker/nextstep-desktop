#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

MODE="${1:-apply}"

case "${MODE}" in
  download)
    while read -r SESSION _; do
      [[ -z "${SESSION}" ]] && continue
      if [[ "$(loginctl show-session "${SESSION}" -p IdleHint --value 2>/dev/null)" == "no" ]]; then
        echo "Active user session detected; postponing background download."
        exit 0
      fi
    done < <(loginctl list-sessions --no-legend 2>/dev/null || true)

    set +e
    /usr/bin/checkupdates -d
    STATUS=$?
    set -e
    [[ ${STATUS} -eq 2 ]] && exit 0
    exit "${STATUS}"
    ;;
  apply)
    if findmnt -n -o FSTYPE / | grep -qx btrfs && snapper -c root get-config >/dev/null 2>&1; then
      PRE_NUMBER="$(snapper -c root create --type pre --print-number \
        --description "Before system update $(date --iso-8601=seconds)" \
        --cleanup-algorithm number)"
      if pacman -Syu; then
        snapper -c root create --type post --pre-number "${PRE_NUMBER}" \
          --description "After successful system update $(date --iso-8601=seconds)" \
          --cleanup-algorithm number
      else
        echo "Update failed. Pre-update snapshot: ${PRE_NUMBER}" >&2
        exit 1
      fi
      exit 0
    fi
    exec pacman -Syu
    ;;
  audit)
    arch-audit
    ;;
  *)
    echo "Usage: $0 {download|apply|audit}"
    exit 2
    ;;
esac
