#!/usr/bin/env bash
set -Eeuo pipefail

REQUEST_CONFIG="${1:?Missing setup configuration}"
REQUEST_BASENAME="$(basename -- "${REQUEST_CONFIG}")"
RUNTIME_DIR=/run/nextstep-installer
PROGRESS="${RUNTIME_DIR}/${REQUEST_BASENAME}.progress"
LOG="${RUNTIME_DIR}/install.log"
CONFIG="${RUNTIME_DIR}/config.json"
FALLBACK_BACKUP="${RUNTIME_DIR}/BOOTX64.EFI.backup"
LOADER_BACKUP="${RUNTIME_DIR}/loader.conf.backup"
INSTALL_MAPPER="nextstep-install-root"
MOUNTS_ACTIVE=0
MAPPER_OPENED=0
CURRENT_PHASE="Preparing installation"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Administrator permission is required." >&2
  exit 1
fi
[[ "${REQUEST_BASENAME}" =~ ^nextstep-[A-Za-z0-9._-]+\.json$ ]] || {
  echo "The setup configuration name is invalid." >&2
  exit 2
}
[[ "$(readlink -f -- "$(dirname -- "${REQUEST_CONFIG}")")" == /tmp ]] || {
  echo "The setup configuration must be created in /tmp." >&2
  exit 2
}

install -d -o root -g wheel -m0750 "${RUNTIME_DIR}"
exec 9>"${RUNTIME_DIR}/installer.lock"
flock -n 9 || {
  echo "Another installation is already running." >&2
  exit 1
}
rm -f "${PROGRESS}" "${LOG}" "${CONFIG}" \
  "${FALLBACK_BACKUP}" "${LOADER_BACKUP}"
install -o root -g wheel -m0640 /dev/null "${PROGRESS}"
install -o root -g wheel -m0640 /dev/null "${LOG}"
install -o root -g root -m0600 /dev/null "${CONFIG}"

if ! python - "${REQUEST_CONFIG}" "${CONFIG}" "${SUDO_UID:-0}" <<'PY'
import json
import os
import stat
import sys

source, destination, expected_uid = sys.argv[1], sys.argv[2], int(sys.argv[3])
flags = os.O_RDONLY | os.O_CLOEXEC
flags |= getattr(os, "O_NOFOLLOW", 0)
descriptor = os.open(source, flags)
try:
    metadata = os.fstat(descriptor)
    if not stat.S_ISREG(metadata.st_mode):
        raise ValueError("configuration is not a regular file")
    if metadata.st_uid != expected_uid:
        raise ValueError("configuration has an unexpected owner")
    if metadata.st_mode & 0o077:
        raise ValueError("configuration permissions are too broad")
    if not 0 < metadata.st_size <= 65536:
        raise ValueError("configuration size is invalid")
    with os.fdopen(descriptor, "rb", closefd=False) as stream:
        payload = stream.read(65537)
    data = json.loads(payload.decode("utf-8"))
    if not isinstance(data, dict):
        raise ValueError("configuration must be a JSON object")
    if any(
        "\x00" in value
        for value in data.values()
        if isinstance(value, str)
    ):
        raise ValueError("configuration contains a null character")
    with open(destination, "wb") as stream:
        stream.write(payload)
    current = os.lstat(source)
    if (current.st_dev, current.st_ino) == (metadata.st_dev, metadata.st_ino):
        os.unlink(source)
finally:
    os.close(descriptor)
PY
then
  printf '%s\n' \
    '0|Installation failed: the setup configuration could not be verified' \
    > "${PROGRESS}"
  rm -f "${CONFIG}"
  exit 1
fi

exec >>"${LOG}" 2>&1

progress() {
  CURRENT_PHASE="$2"
  printf '%s|%s\n' "$1" "$2" > "${PROGRESS}"
}

unmount_install_tree() {
  local _attempt target

  [[ "${MOUNTS_ACTIVE}" -eq 1 ]] || return 0
  sync

  for _attempt in 1 2 3 4; do
    if umount -R /mnt 2>/dev/null; then
      MOUNTS_ACTIVE=0
      return 0
    fi

    while IFS= read -r target; do
      [[ -n "${target}" ]] && umount "${target}" 2>/dev/null || true
    done < <(
      findmnt -Rrn -o TARGET /mnt 2>/dev/null |
        awk '{ print length($0), $0 }' |
        sort -rn |
        cut -d' ' -f2-
    )

    if ! mountpoint -q /mnt; then
      MOUNTS_ACTIVE=0
      return 0
    fi
    sleep 1
  done

  echo "Warning: using lazy detach for a busy final installation mount."
  umount -Rl /mnt 2>/dev/null || true
  MOUNTS_ACTIVE=0
}

close_install_mapper() {
  local _attempt

  [[ "${MAPPER_OPENED}" -eq 1 ]] || return 0
  for _attempt in 1 2 3 4 5; do
    if cryptsetup close "${INSTALL_MAPPER}" 2>/dev/null; then
      MAPPER_OPENED=0
      return 0
    fi
    udevadm settle 2>/dev/null || true
    sleep 1
  done

  echo "Warning: encrypted installer mapping remains open until live-system shutdown."
  MAPPER_OPENED=0
}

cleanup_mounts() {
  set +e
  trap - ERR
  unmount_install_tree
  close_install_mapper
}

restore_efi_backups() {
  if [[ -f "${FALLBACK_BACKUP}" && -d /mnt/boot/efi ]]; then
    install -Dm0644 "${FALLBACK_BACKUP}" \
      /mnt/boot/efi/EFI/BOOT/BOOTX64.EFI
  fi
  if [[ -f "${LOADER_BACKUP}" && -d /mnt/boot/efi ]]; then
    install -Dm0644 "${LOADER_BACKUP}" \
      /mnt/boot/efi/loader/loader.conf
  fi
}

fail() {
  trap - ERR
  progress 0 "Installation failed: $1"
  restore_efi_backups
  cleanup_mounts
  rm -f "${CONFIG}" "${FALLBACK_BACKUP}" "${LOADER_BACKUP}"
  exit 1
}
trap 'fail "${CURRENT_PHASE} could not finish (internal line ${LINENO})"' ERR

read_json_default() {
  python - "${CONFIG}" "$1" "$2" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as stream:
    data = json.load(stream)
value = data.get(sys.argv[2], sys.argv[3])
print(value)
PY
}

parent_disk() {
  local parent
  parent="$(lsblk -ndo PKNAME "$1" 2>/dev/null | head -n1)"
  [[ -n "${parent}" ]] || return 1
  [[ "${parent}" == /dev/* ]] || parent="/dev/${parent}"
  printf '%s\n' "${parent}"
}

unmount_device() {
  local target
  while IFS= read -r target; do
    [[ -n "${target}" ]] && umount "${target}"
  done < <(findmnt -rn -S "$1" -o TARGET 2>/dev/null | sort -r)
}

ensure_install_resources_available() {
  if findmnt -rn -o TARGET |
    grep -qE '^/mnt(/|$)'; then
    fail "the installer mount point /mnt is already in use"
  fi
  [[ ! -e "/dev/mapper/${INSTALL_MAPPER}" ]] ||
    fail "the installer encryption mapping is already in use"
}

enable_multilib() {
  local config="$1"
  sed -i \
    '/^#\[multilib\]$/,/^#Include = \/etc\/pacman.d\/mirrorlist$/ s/^#//' \
    "${config}"
}

check_repositories() {
  progress 1 "Checking the internet connection and package repositories"
  enable_multilib /etc/pacman.conf
  pacman -Sy --noconfirm
}

select_install_source() {
  case "${INSTALL_SOURCE}" in
    online)
      check_repositories ||
        fail "connect to the internet, or use Automatic/Offline installation source"
      ;;
    offline)
      progress 1 "Using the offline installer from the live USB"
      ;;
    auto)
      if check_repositories; then
        INSTALL_SOURCE=online
        progress 2 "Using online package repositories"
      else
        INSTALL_SOURCE=offline
        progress 2 "No internet detected; using the offline installer from the live USB"
      fi
      ;;
  esac
}

install_offline_system() {
  progress 42 "Installing the offline system from the live USB"

  if command -v rsync >/dev/null 2>&1; then
    rsync -aAXH --numeric-ids \
      --exclude=/dev/* \
      --exclude=/proc/* \
      --exclude=/sys/* \
      --exclude=/run/* \
      --exclude=/tmp/* \
      --exclude=/mnt/* \
      --exclude=/media/* \
      --exclude=/lost+found \
      --exclude=/var/cache/pacman/pkg/* \
      --exclude=/home/nextstep/.cache/* \
      / /mnt/
  else
    command -v tar >/dev/null 2>&1 ||
      fail "offline installation requires rsync or tar in the live system"
    tar --xattrs --acls --one-file-system \
      --exclude='./dev/*' \
      --exclude='./proc/*' \
      --exclude='./sys/*' \
      --exclude='./run/*' \
      --exclude='./tmp/*' \
      --exclude='./mnt/*' \
      --exclude='./media/*' \
      --exclude='./lost+found' \
      --exclude='./var/cache/pacman/pkg/*' \
      --exclude='./home/nextstep/.cache/*' \
      -C / -cpf - . | tar --xattrs --acls -C /mnt -xpf -
  fi

  rm -rf /mnt/home/nextstep
  rm -f \
    /mnt/etc/systemd/system/lightdm.service.d/10-nextstep-live-user.conf \
    /mnt/etc/systemd/system/nextstep-live-user.service \
    /mnt/etc/systemd/system/multi-user.target.wants/nextstep-live-user.service \
    /mnt/etc/xdg/autostart/nextstep-installer.desktop \
    /mnt/etc/skel/.config/autostart/nextstep-installer.desktop \
    /mnt/etc/sudoers.d/00-nextstep-live \
    /mnt/usr/lib/sysusers.d/nextstep-live.conf

  install -Dm0644 /dev/stdin /mnt/etc/lightdm/lightdm.conf.d/90-nextstep-cinnamon.conf <<'EOF'
[Seat:*]
greeter-session=lightdm-slick-greeter
user-session=cinnamon
EOF

  install -d /mnt/var/cache/pacman/pkg
  : > /mnt/etc/machine-id
  rm -f /mnt/var/lib/dbus/machine-id
  install -d /mnt/var/lib/dbus
  ln -sf /etc/machine-id /mnt/var/lib/dbus/machine-id
}

install_online_system() {
  progress 42 "Installing packages from online repositories"
  pacstrap -K /mnt base grub efibootmgr sudo "${PACKAGES[@]}"
}

INSTALL_MODE="$(read_json_default install_mode erase)"
INSTALL_SOURCE="$(read_json_default install_source auto)"
DISK="$(read_json_default disk "")"
ROOT_PART="$(read_json_default root_partition "")"
EFI_PART="$(read_json_default efi_partition "")"
WINDOWS_PART="$(read_json_default windows_partition "")"
NEXTSTEP_SIZE_GB="$(read_json_default nextstep_size_gb 0)"
USERNAME="$(read_json_default username "")"
FULL_NAME="$(read_json_default full_name "")"
HOSTNAME="$(read_json_default hostname "")"
PASSWORD="$(read_json_default password "")"
ENCRYPTION_PASSWORD="$(read_json_default encryption_password "")"
TIMEZONE="$(read_json_default timezone UTC)"
ENCRYPT="$(read_json_default encrypt True)"
SECURE_BOOT="$(read_json_default secure_boot False)"

[[ "${INSTALL_MODE}" == "erase" || "${INSTALL_MODE}" == "manual" || "${INSTALL_MODE}" == "auto_dual" ]] ||
  fail "the installation mode is invalid"
[[ "${INSTALL_SOURCE}" == "auto" || "${INSTALL_SOURCE}" == "online" ||
  "${INSTALL_SOURCE}" == "offline" ]] || fail "the installer source is invalid"
[[ "${USERNAME}" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] ||
  fail "the username is invalid"
[[ "${USERNAME}" != "root" ]] || fail "the username root is reserved"
[[ "${FULL_NAME}" != *$'\n'* && "${FULL_NAME}" != *$'\r'* &&
  "${FULL_NAME}" != *:* && "${#FULL_NAME}" -le 64 ]] ||
  fail "the account name is invalid"
[[ "${HOSTNAME}" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]] ||
  fail "the computer name is invalid"
[[ "${#PASSWORD}" -ge 8 ]] || fail "the account password is too short"
[[ "${#PASSWORD}" -le 1024 && "${PASSWORD}" != *$'\n'* &&
  "${PASSWORD}" != *$'\r'* ]] || fail "the account password is invalid"
[[ "${ENCRYPT}" == "True" || "${ENCRYPT}" == "False" ]] ||
  fail "the encryption choice is invalid"
[[ "${SECURE_BOOT}" == "True" || "${SECURE_BOOT}" == "False" ]] ||
  fail "the Secure Boot choice is invalid"
if [[ "${ENCRYPT}" == "True" ]]; then
  [[ "${#ENCRYPTION_PASSWORD}" -ge 12 &&
    "${#ENCRYPTION_PASSWORD}" -le 1024 &&
    "${ENCRYPTION_PASSWORD}" != *$'\n'* &&
    "${ENCRYPTION_PASSWORD}" != *$'\r'* ]] ||
    fail "the disk encryption password is invalid"
  [[ "${ENCRYPTION_PASSWORD}" != "${PASSWORD}" ]] ||
    fail "the disk encryption password must differ from the account password"
fi
ZONE_PATH=""
if [[ "${TIMEZONE}" =~ ^[A-Za-z0-9_+.-]+(/[A-Za-z0-9_+.-]+)*$ ]] &&
  [[ "/${TIMEZONE}/" != *"/../"* && "/${TIMEZONE}/" != *"/./"* ]]; then
  ZONE_PATH="$(realpath -e -- "/usr/share/zoneinfo/${TIMEZONE}" 2>/dev/null || true)"
fi
if [[ ! -f "${ZONE_PATH}" || "${ZONE_PATH}" != /usr/share/zoneinfo/* ]]; then
  TIMEZONE=UTC
fi

BIOS_MODE=1
[[ -d /sys/firmware/efi ]] && BIOS_MODE=0
FORMAT_EFI=0
LIVE_SOURCE="$(findmnt -nro SOURCE /run/archiso/bootmnt 2>/dev/null || true)"
LIVE_PARENT="$(parent_disk "${LIVE_SOURCE}" 2>/dev/null || true)"

if [[ "${INSTALL_MODE}" == "erase" ]]; then
  [[ -b "${DISK}" ]] || fail "the selected disk is unavailable"
  [[ "$(lsblk -ndo TYPE "${DISK}")" == "disk" ]] ||
    fail "the erase target is not a whole disk"
  DISK_NAME="$(basename "${DISK}")"
  [[ ! "${DISK_NAME}" =~ ^(zram|loop|ram|sr|fd) ]] ||
    fail "virtual memory, loop, and optical devices cannot be installation targets"
  [[ -z "${LIVE_PARENT}" || "${DISK}" != "${LIVE_PARENT}" ]] ||
    fail "the live USB cannot be selected as the installation disk"
  DISK_SIZE="$(blockdev --getsize64 "${DISK}")"
  [[ "${DISK_SIZE}" -ge 34359738368 ]] ||
    fail "the installation disk must be at least 32 GiB"

  if [[ "${DISK}" =~ [0-9]$ ]]; then
    PART_PREFIX="${DISK}p"
  else
    PART_PREFIX="${DISK}"
  fi

  select_install_source
  swapoff -a || true
  ensure_install_resources_available
  progress 3 "Erasing and partitioning the selected disk"
  wipefs --all --force "${DISK}"
  sgdisk --zap-all "${DISK}"
  if [[ "${BIOS_MODE}" -eq 0 ]]; then
    sgdisk -n 1:0:+1G -t 1:ef00 -c 1:"NextStep EFI" "${DISK}"
    sgdisk -n 2:0:0 -t 2:8300 -c 2:"NextStep Desktop" "${DISK}"
    ROOT_PART="${PART_PREFIX}2"
    EFI_PART="${PART_PREFIX}1"
    FORMAT_EFI=1
  else
    sgdisk -n 1:0:+2M -t 1:ef02 -c 1:"BIOS boot" "${DISK}"
    sgdisk -n 2:0:0 -t 2:8300 -c 2:"NextStep Desktop" "${DISK}"
    ROOT_PART="${PART_PREFIX}2"
  fi
  partprobe "${DISK}"
  udevadm settle
elif [[ "${INSTALL_MODE}" == "auto_dual" ]]; then
  [[ -b "${WINDOWS_PART}" ]] || fail "the selected Windows partition is unavailable"
  [[ "$(lsblk -ndo FSTYPE "${WINDOWS_PART}" | tr '[:upper:]' '[:lower:]')" == "ntfs" ]] ||
    fail "the selected Windows partition does not use the NTFS filesystem"
  DISK="$(parent_disk "${WINDOWS_PART}")" ||
    fail "the parent disk for the Windows partition was not found"
  [[ -z "${LIVE_PARENT}" || "${DISK}" != "${LIVE_PARENT}" ]] ||
    fail "the live USB cannot be selected"
  DISK_NAME="$(basename "${DISK}")"
  [[ ! "${DISK_NAME}" =~ ^(zram|loop|ram|sr|fd) ]] ||
    fail "virtual memory, loop, and optical devices cannot be installation targets"

  PART_NUM="$(lsblk -ndo PARTN "${WINDOWS_PART}")"
  [[ -n "${PART_NUM}" ]] || fail "could not determine partition number for ${WINDOWS_PART}"

  PARTITION_TABLE="$(lsblk -ndo PTTYPE "${DISK}" | head -n1)"
  [[ "${PARTITION_TABLE}" == "gpt" ]] || fail "automatic alongside installation is only supported on GPT disks"

  current_win_size_bytes="$(blockdev --getsize64 "${WINDOWS_PART}")"
  carve_bytes=$((NEXTSTEP_SIZE_GB * 1024 * 1024 * 1024))
  new_win_size_bytes=$((current_win_size_bytes - carve_bytes))

  [[ "${carve_bytes}" -ge 42949672960 ]] || fail "NextStep space must be at least 40 GB"
  [[ "${new_win_size_bytes}" -ge 21474836480 ]] || fail "Windows partition would be left with less than 20 GB"

  if [[ "${BIOS_MODE}" -eq 0 && -z "${EFI_PART}" ]]; then
    EFI_PART="$(lsblk -npo PATH,PARTTYPE "${DISK}" | grep -i "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" | head -n1 | awk '{print $1}')"
    if [[ -z "${EFI_PART}" ]]; then
      EFI_PART="$(lsblk -npo PATH,FSTYPE,PARTLABEL "${DISK}" | grep -E -i 'vfat|fat32' | grep -i 'efi' | head -n1 | awk '{print $1}')"
    fi
    [[ -n "${EFI_PART}" ]] || fail "could not locate the EFI System Partition on ${DISK}"
  fi

  select_install_source
  swapoff -a || true
  ensure_install_resources_available
  unmount_device "${WINDOWS_PART}"
  [[ -n "${EFI_PART}" ]] && unmount_device "${EFI_PART}"

  progress 3 "Resizing NTFS filesystem on ${WINDOWS_PART}"
  if ! yes y | ntfsresize -f -s "${new_win_size_bytes}" "${WINDOWS_PART}"; then
    fail "could not shrink the Windows NTFS filesystem"
  fi

  progress 4 "Shrinking partition and creating NextStep volume on ${DISK}"
  START_SECTOR="$(sgdisk -i "${PART_NUM}" "${DISK}" | grep "First sector:" | awk '{print $3}')"
  [[ -n "${START_SECTOR}" ]] || fail "could not determine start sector of ${WINDOWS_PART}"

  sector_size="$(blockdev --getss "${DISK}")"
  [[ -n "${sector_size}" && "${sector_size}" -gt 0 ]] || sector_size=512

  new_win_size_sectors=$((new_win_size_bytes / sector_size))
  NEW_END_SECTOR=$((START_SECTOR + new_win_size_sectors - 1))

  if ! sgdisk -d "${PART_NUM}" \
              -n "${PART_NUM}:${START_SECTOR}:${NEW_END_SECTOR}" \
              -t "${PART_NUM}:0700" \
              -c "${PART_NUM}:Windows" \
              -n 0:$((NEW_END_SECTOR + 1)):0 \
              -t 0:8300 \
              -c 0:"NextStep-Install-ROOT" \
              "${DISK}"; then
    fail "failed to resize partitions using sgdisk"
  fi

  partprobe "${DISK}"
  udevadm settle

  ROOT_PART="$(lsblk -npo PATH,PARTLABEL "${DISK}" | grep -i "NextStep-Install-ROOT" | head -n1 | awk '{print $1}')"
  [[ -b "${ROOT_PART}" ]] || fail "could not locate the new NextStep partition"

  NEW_PART_NUM="$(lsblk -ndo PARTN "${ROOT_PART}")"
  [[ -n "${NEW_PART_NUM}" ]] || fail "could not determine partition number of new NextStep partition"

  sgdisk -c "${NEW_PART_NUM}:NextStep Desktop" "${DISK}"
  partprobe "${DISK}"
  udevadm settle

  FORMAT_EFI=0
else
  progress 3 "Validating the selected partitions"
  [[ -b "${ROOT_PART}" ]] || fail "the selected root partition is unavailable"
  [[ "$(lsblk -ndo TYPE "${ROOT_PART}")" == "part" ]] ||
    fail "the root target must be a disk partition"
  DISK="$(parent_disk "${ROOT_PART}")" ||
    fail "the parent disk for the root partition was not found"
  [[ -z "${LIVE_PARENT}" || "${DISK}" != "${LIVE_PARENT}" ]] ||
    fail "a partition on the live USB cannot be selected"
  [[ "${ROOT_PART}" != "${LIVE_SOURCE}" ]] ||
    fail "the live media partition cannot be selected"
  ROOT_SIZE="$(blockdev --getsize64 "${ROOT_PART}")"
  [[ "${ROOT_SIZE}" -ge 32212254720 ]] ||
    fail "the root partition must be at least 30 GB"

  if [[ "${BIOS_MODE}" -eq 0 ]]; then
    [[ -b "${EFI_PART}" ]] || fail "the selected EFI partition is unavailable"
    [[ "${EFI_PART}" != "${ROOT_PART}" ]] ||
      fail "the root and EFI partitions must be different"
    [[ "$(lsblk -ndo TYPE "${EFI_PART}")" == "part" ]] ||
      fail "the EFI target must be a disk partition"
    EFI_PARENT="$(parent_disk "${EFI_PART}")" ||
      fail "the parent disk for the EFI partition was not found"
    [[ -z "${LIVE_PARENT}" || "${EFI_PARENT}" != "${LIVE_PARENT}" ]] ||
      fail "the live USB EFI partition cannot be selected"
    EFI_FS="$(lsblk -ndo FSTYPE "${EFI_PART}" | tr '[:upper:]' '[:lower:]')"
    [[ "${EFI_FS}" == "vfat" || "${EFI_FS}" == "fat" || "${EFI_FS}" == "fat32" ]] ||
      fail "the selected EFI System Partition must use FAT32"
    EFI_TABLE="$(lsblk -ndo PTTYPE "${EFI_PARENT}" | head -n1)"
    EFI_PARTTYPE="$(lsblk -ndo PARTTYPE "${EFI_PART}" | tr '[:upper:]' '[:lower:]')"
    if [[ "${EFI_TABLE}" == "gpt" ]]; then
      [[ "${EFI_PARTTYPE}" == "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" ]] ||
        fail "the selected FAT32 partition is not marked as an EFI System Partition"
    elif [[ "${EFI_TABLE}" == "dos" ]]; then
      [[ "${EFI_PARTTYPE}" =~ ^(0x)?ef$ ]] ||
        fail "the selected FAT32 partition is not marked as an EFI System Partition"
    fi
  else
    PARTITION_TABLE="$(lsblk -ndo PTTYPE "${DISK}" | head -n1)"
    if [[ "${PARTITION_TABLE}" == "gpt" ]]; then
      lsblk -nrpo PARTTYPE "${DISK}" |
        grep -qi '21686148-6449-6e6f-744e-656564454649' ||
        fail "BIOS installation on GPT requires an existing BIOS boot partition"
    fi
  fi

  select_install_source
  swapoff -a || true
  ensure_install_resources_available
  unmount_device "${ROOT_PART}"
  [[ -n "${EFI_PART}" ]] && unmount_device "${EFI_PART}"
  wipefs --all --force "${ROOT_PART}"
fi

progress 8 "Creating the encrypted system volume"
ROOT_DEVICE="${ROOT_PART}"
if [[ "${ENCRYPT}" == "True" ]]; then
  CRYPT_OPTIONS=(--type luks2 --batch-mode)
  if [[ "${BIOS_MODE}" -eq 1 ]]; then
    CRYPT_OPTIONS+=(--pbkdf pbkdf2)
  fi
  printf '%s' "${ENCRYPTION_PASSWORD}" |
    cryptsetup luksFormat "${CRYPT_OPTIONS[@]}" "${ROOT_PART}" -
  printf '%s' "${ENCRYPTION_PASSWORD}" |
    cryptsetup open --key-file - "${ROOT_PART}" "${INSTALL_MAPPER}"
  MAPPER_OPENED=1
  ROOT_DEVICE="/dev/mapper/${INSTALL_MAPPER}"
fi

progress 11 "Creating the Btrfs system layout"
mkfs.btrfs -f -L NextStep "${ROOT_DEVICE}"
mount "${ROOT_DEVICE}" /mnt
MOUNTS_ACTIVE=1
for volume in @ @home @var_log @snapshots; do
  btrfs subvolume create "/mnt/${volume}"
done
umount /mnt
mount -o noatime,compress=zstd,subvol=@ "${ROOT_DEVICE}" /mnt
mkdir -p /mnt/{home,var/log,.snapshots,boot}
mount -o noatime,compress=zstd,subvol=@home "${ROOT_DEVICE}" /mnt/home
mount -o noatime,compress=zstd,subvol=@var_log "${ROOT_DEVICE}" /mnt/var/log
mount -o noatime,compress=zstd,subvol=@snapshots "${ROOT_DEVICE}" /mnt/.snapshots
if [[ "${BIOS_MODE}" -eq 0 ]]; then
  if [[ "${FORMAT_EFI}" -eq 1 ]]; then
    mkfs.fat -F32 -n NEXTSTEP "${EFI_PART}"
  fi
  mkdir -p /mnt/boot/efi
  mount -t vfat "${EFI_PART}" /mnt/boot/efi
  if [[ "${ENCRYPT}" == "True" || "${SECURE_BOOT}" == "True" ]]; then
    EFI_FREE="$(df --output=avail -B1 /mnt/boot/efi | tail -n1 | tr -d ' ')"
    [[ "${EFI_FREE}" -ge 314572800 ]] ||
      fail "the EFI partition needs at least 300 MB free for secure unified boot images"
  fi
fi

progress 15 "Installing the desktop and applications"
mapfile -t PACKAGES < <(
  grep -Ev '^\s*(#|$)' /opt/nextstep-os/packages.txt |
    grep -vx snap-pac |
    sort -u
)
if [[ "${INSTALL_SOURCE}" == "online" ]]; then
  install_online_system
else
  install_offline_system
fi
enable_multilib /mnt/etc/pacman.conf
genfstab -U /mnt > /mnt/etc/fstab

progress 70 "Configuring your account and computer"
ln -sf "/usr/share/zoneinfo/${TIMEZONE}" /mnt/etc/localtime
arch-chroot /mnt hwclock --systohc
sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /mnt/etc/locale.gen
arch-chroot /mnt locale-gen
printf 'LANG=en_US.UTF-8\n' > /mnt/etc/locale.conf
printf '%s\n' "${HOSTNAME}" > /mnt/etc/hostname
cat > /mnt/etc/hosts <<EOF
127.0.0.1 localhost
::1 localhost
127.0.1.1 ${HOSTNAME}.localdomain ${HOSTNAME}
EOF
if arch-chroot /mnt getent passwd nextstep >/dev/null 2>&1; then
  arch-chroot /mnt userdel -r nextstep 2>/dev/null ||
    arch-chroot /mnt userdel nextstep 2>/dev/null || true
fi
arch-chroot /mnt getent passwd "${USERNAME}" >/dev/null 2>&1 &&
  fail "the selected username is reserved by a system account"
arch-chroot /mnt useradd -m -c "${FULL_NAME}" \
  -G wheel -s /bin/bash "${USERNAME}"
printf '%s:%s\n' "${USERNAME}" "${PASSWORD}" | arch-chroot /mnt chpasswd
arch-chroot /mnt passwd -l root
install -Dm0440 /dev/stdin /mnt/etc/sudoers.d/10-nextstep-wheel <<'EOF'
%wheel ALL=(ALL:ALL) ALL
EOF

progress 76 "Applying NextStep appearance and system defaults"
install -d /mnt/opt/nextstep-os
cp -a /opt/nextstep-os/. /mnt/opt/nextstep-os/
for wallpaper in \
  nextstep-desktop.png \
  nextstep-light-desktop.svg \
  nextstep-glass-desktop.svg; do
  if [[ -f "/usr/share/backgrounds/nextstep/${wallpaper}" ]]; then
    install -Dm0644 "/usr/share/backgrounds/nextstep/${wallpaper}" \
      "/mnt/usr/share/backgrounds/nextstep/${wallpaper}"
  fi
done
for path in \
  /usr/share/icons/Papirus \
  /usr/share/icons/Sweet-cursors \
  /usr/share/themes/WhiteSur-Light \
  /usr/share/themes/WhiteSur-Dark \
  /usr/share/licenses/nextstep-whitesur; do
  [[ -e "${path}" ]] && cp -a --parents "${path}" /mnt
done
NEXTSTEP_SKIP_PACKAGE_INSTALL=1 \
  arch-chroot /mnt /opt/nextstep-os/install-workstation.sh
if [[ "${INSTALL_SOURCE}" == "online" ]]; then
  arch-chroot /mnt pacman -S --needed --noconfirm snap-pac
fi

progress 88 "Installing the boot loader"
if [[ "${ENCRYPT}" == "True" ]]; then
  sed -i \
    's/^HOOKS=.*/HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck)/' \
    /mnt/etc/mkinitcpio.conf
fi

USE_UKI=0
if [[ "${BIOS_MODE}" -eq 0 ]] &&
  [[ "${ENCRYPT}" == "True" || "${SECURE_BOOT}" == "True" ]]; then
  USE_UKI=1
fi

if [[ "${USE_UKI}" -eq 1 ]]; then
  if [[ "${ENCRYPT}" == "True" ]]; then
    ROOT_UUID="$(blkid -s UUID -o value "${ROOT_PART}")"
    KERNEL_CMDLINE="cryptdevice=UUID=${ROOT_UUID}:nextstep-root root=/dev/mapper/nextstep-root rw rootflags=subvol=@"
  else
    ROOT_UUID="$(blkid -s UUID -o value "${ROOT_PART}")"
    KERNEL_CMDLINE="root=UUID=${ROOT_UUID} rw rootflags=subvol=@"
  fi
  printf '%s quiet loglevel=3 rd.systemd.show_status=auto vt.global_cursor_default=0 nowatchdog lsm=landlock,lockdown,yama,integrity,apparmor,bpf\n' \
    "${KERNEL_CMDLINE}" > /mnt/etc/kernel/cmdline
  install -d /mnt/boot/efi/EFI/Linux
  install -Dm0644 /dev/stdin /mnt/etc/mkinitcpio.d/linux-zen.preset <<'EOF'
ALL_config="/etc/mkinitcpio.conf"
ALL_kver="/boot/vmlinuz-linux-zen"
PRESETS=('default')
default_uki="/boot/efi/EFI/Linux/nextstep-linux-zen.efi"
default_options="--cmdline /etc/kernel/cmdline"
EOF
  PRESERVE_FALLBACK=0
  PRESERVE_LOADER=0
  if [[ "${INSTALL_MODE}" == "manual" ]]; then
    if [[ -f /mnt/boot/efi/EFI/BOOT/BOOTX64.EFI ]]; then
      cp -a /mnt/boot/efi/EFI/BOOT/BOOTX64.EFI "${FALLBACK_BACKUP}"
      PRESERVE_FALLBACK=1
    fi
    if [[ -f /mnt/boot/efi/loader/loader.conf ]]; then
      cp -a /mnt/boot/efi/loader/loader.conf "${LOADER_BACKUP}"
      PRESERVE_LOADER=1
    fi
  fi
  arch-chroot /mnt mkinitcpio -P
  arch-chroot /mnt bootctl --esp-path=/boot/efi install
  if [[ "${PRESERVE_FALLBACK}" -eq 1 ]]; then
    install -Dm0644 "${FALLBACK_BACKUP}" \
      /mnt/boot/efi/EFI/BOOT/BOOTX64.EFI
    install -d /mnt/var/lib/nextstep-os
    touch /mnt/var/lib/nextstep-os/preserve-efi-fallback
  fi
  if [[ "${PRESERVE_LOADER}" -eq 1 ]]; then
    install -Dm0644 "${LOADER_BACKUP}" \
      /mnt/boot/efi/loader/loader.conf
  else
    install -Dm0644 /dev/stdin /mnt/boot/efi/loader/loader.conf <<'EOF'
default @saved
timeout 5
console-mode keep
auto-entries yes
auto-firmware yes
EOF
  fi
  install -d /mnt/boot/efi/loader
  touch /mnt/boot/efi/loader/loader.conf
  for setting in \
    'timeout 5' \
    'auto-entries yes' \
    'auto-firmware yes'; do
    key="${setting%% *}"
    if grep -q "^${key}[[:space:]]" /mnt/boot/efi/loader/loader.conf; then
      sed -i "s/^${key}[[:space:]].*/${setting}/" \
        /mnt/boot/efi/loader/loader.conf
    else
      printf '%s\n' "${setting}" >> /mnt/boot/efi/loader/loader.conf
    fi
  done
  rm -f "${FALLBACK_BACKUP}" "${LOADER_BACKUP}"
else
  if [[ "${ENCRYPT}" == "True" ]]; then
    ROOT_UUID="$(blkid -s UUID -o value "${ROOT_PART}")"
    sed -i \
      "s|^GRUB_CMDLINE_LINUX=.*|GRUB_CMDLINE_LINUX=\"cryptdevice=UUID=${ROOT_UUID}:nextstep-root root=/dev/mapper/nextstep-root\"|" \
      /mnt/etc/default/grub
    grep -q '^GRUB_ENABLE_CRYPTODISK=' /mnt/etc/default/grub &&
      sed -i 's/^GRUB_ENABLE_CRYPTODISK=.*/GRUB_ENABLE_CRYPTODISK=y/' \
        /mnt/etc/default/grub ||
      printf 'GRUB_ENABLE_CRYPTODISK=y\n' >> /mnt/etc/default/grub
  fi
  sed -i \
    's/^GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT="quiet loglevel=3 rd.systemd.show_status=auto vt.global_cursor_default=0 nowatchdog lsm=landlock,lockdown,yama,integrity,apparmor,bpf"/' \
    /mnt/etc/default/grub
  grep -q '^GRUB_DISABLE_OS_PROBER=' /mnt/etc/default/grub &&
    sed -i 's/^GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=false/' \
      /mnt/etc/default/grub ||
    printf 'GRUB_DISABLE_OS_PROBER=false\n' >> /mnt/etc/default/grub
  for setting in \
    'GRUB_TIMEOUT_STYLE=menu' \
    'GRUB_TIMEOUT=5'; do
    key="${setting%%=*}"
    if grep -q "^${key}=" /mnt/etc/default/grub; then
      sed -i "s/^${key}=.*/${setting}/" /mnt/etc/default/grub
    else
      printf '%s\n' "${setting}" >> /mnt/etc/default/grub
    fi
  done
  arch-chroot /mnt mkinitcpio -P
  if [[ "${BIOS_MODE}" -eq 0 ]]; then
    GRUB_INSTALL_ARGS=(
      --target=x86_64-efi
      --efi-directory=/boot/efi
      --bootloader-id=NextStep
    )
    [[ "${INSTALL_MODE}" == "erase" ]] && GRUB_INSTALL_ARGS+=(--removable)
    arch-chroot /mnt grub-install "${GRUB_INSTALL_ARGS[@]}"
  else
    arch-chroot /mnt grub-install --target=i386-pc "${DISK}"
  fi
  rm -f /mnt/etc/grub.d/42_nextstep_windows
  if [[ "${BIOS_MODE}" -eq 0 ]] &&
    [[ -f /mnt/boot/efi/EFI/Microsoft/Boot/bootmgfw.efi ]] &&
    ! arch-chroot /mnt os-prober 2>/dev/null | grep -qi 'windows'; then
    install -Dm0755 /dev/stdin /mnt/etc/grub.d/42_nextstep_windows <<'EOF'
#!/bin/sh
cat <<'MENUENTRY'
menuentry 'Windows Boot Manager' --class windows --class os {
    insmod part_gpt
    insmod fat
    search --no-floppy --file --set=esp /EFI/Microsoft/Boot/bootmgfw.efi
    chainloader (${esp})/EFI/Microsoft/Boot/bootmgfw.efi
}
MENUENTRY
EOF
  fi
  arch-chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg
fi

if [[ "${BIOS_MODE}" -eq 0 && "${SECURE_BOOT}" == "True" ]]; then
  progress 93 "Signing boot files and preparing Secure Boot enrollment"
  arch-chroot /mnt /usr/local/sbin/nextstep-secure-boot install
fi

progress 96 "Finalizing security and services"
arch-chroot /mnt systemctl enable \
  NetworkManager lightdm firewalld apparmor auditd
install -Dm0644 /dev/stdin /mnt/etc/lightdm/lightdm.conf.d/90-nextstep-cinnamon.conf <<'EOF'
[Seat:*]
greeter-session=lightdm-slick-greeter
user-session=cinnamon
EOF
rm -f /mnt/etc/lightdm/lightdm.conf.d/10-nextstep-live.conf
rm -f /mnt/etc/sudoers.d/00-nextstep-live
rm -f /mnt/etc/xdg/autostart/nextstep-installer.desktop
sync
unmount_install_tree
close_install_mapper
PASSWORD=
ENCRYPTION_PASSWORD=
rm -f "${CONFIG}" "${FALLBACK_BACKUP}" "${LOADER_BACKUP}"
progress 100 "Installation complete"
