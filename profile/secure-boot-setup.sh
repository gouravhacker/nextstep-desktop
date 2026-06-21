#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-status}"
ESP="${ESP_PATH:-/boot/efi}"
STATUS_DIR="/var/lib/nextstep-os"
STATUS_FILE="${STATUS_DIR}/secure-boot-status"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0 ${ACTION}"
  exit 1
fi

setup_mode_enabled() {
  local variable
  variable="$(find /sys/firmware/efi/efivars -maxdepth 1 -name 'SetupMode-*' -print -quit 2>/dev/null || true)"
  [[ -n "${variable}" ]] || return 1
  [[ "$(od -An -j4 -N1 -tu1 "${variable}" | tr -d ' ')" == "1" ]]
}

sign_existing() {
  local path
  for path in \
    /boot/vmlinuz-linux \
    /boot/vmlinuz-linux-zen \
    "${ESP}/EFI/NextStep/grubx64.efi" \
    "${ESP}/EFI/systemd/systemd-bootx64.efi"; do
    [[ -f "${path}" ]] && sbctl sign --save "${path}"
  done
  if [[ ! -e /var/lib/nextstep-os/preserve-efi-fallback ]] &&
    [[ -f "${ESP}/EFI/BOOT/BOOTX64.EFI" ]]; then
    sbctl sign --save "${ESP}/EFI/BOOT/BOOTX64.EFI"
  fi
  for path in "${ESP}"/EFI/Linux/*.efi; do
    [[ -f "${path}" ]] && sbctl sign --save "${path}"
  done
}

install_signing_hook() {
  install -Dm0644 /dev/stdin \
    /etc/pacman.d/hooks/95-nextstep-secure-boot.hook <<'EOF'
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = linux
Target = linux-zen
Target = grub
Target = systemd

[Action]
Description = Re-signing NextStep boot files
When = PostTransaction
Exec = /usr/local/sbin/nextstep-secure-boot sign
Depends = sbctl
EOF
}

export_owner_certificate() {
  local source="/var/lib/sbctl/keys/db/db.pem"
  [[ -f "${source}" ]] || return 0
  install -d -m0700 "${ESP}/NextStep-SecureBoot"
  openssl x509 -in "${source}" -outform DER \
    -out "${ESP}/NextStep-SecureBoot/NextStep-db.cer"
  chmod 0644 "${ESP}/NextStep-SecureBoot/NextStep-db.cer"
}

install_owner_keys() {
  [[ -d /sys/firmware/efi ]] || {
    echo "Secure Boot is available only on UEFI systems."
    return 1
  }
  mountpoint -q "${ESP}" || {
    echo "EFI System Partition is not mounted at ${ESP}."
    return 1
  }

  install -d -m0700 "${STATUS_DIR}"
  [[ -f /var/lib/sbctl/keys/db/db.pem ]] || sbctl create-keys
  install_signing_hook
  sign_existing
  export_owner_certificate

  if setup_mode_enabled; then
    sbctl enroll-keys -m
    printf 'enrolled\n' > "${STATUS_FILE}"
    echo "Owner keys enrolled and boot files signed."
  else
    printf 'pending-firmware-enrollment\n' > "${STATUS_FILE}"
    cat <<EOF
Boot files are signed. Firmware is not in Setup Mode, so automatic key
enrollment was skipped. The owner certificate is available at:
  ${ESP}/NextStep-SecureBoot/NextStep-db.cer
EOF
  fi
}

case "${ACTION}" in
  install) install_owner_keys ;;
  sign) sign_existing ;;
  enroll)
    setup_mode_enabled || {
      echo "Firmware must be placed in Secure Boot Setup Mode first."
      exit 1
    }
    sbctl enroll-keys -m
    install_signing_hook
    sign_existing
    install -d -m0700 "${STATUS_DIR}"
    printf 'enrolled\n' > "${STATUS_FILE}"
    ;;
  status)
    sbctl status || true
    [[ -f "${STATUS_FILE}" ]] && cat "${STATUS_FILE}"
    ;;
  *)
    echo "Usage: $0 {install|sign|enroll|status}"
    exit 2
    ;;
esac
