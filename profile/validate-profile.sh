#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
for file in *.sh; do
  bash -n "${file}"
done
python -m py_compile nextstep-setup.py
python -m py_compile nextstep-local-ai.py
python -m py_compile nextstep-live-wallpaper.py
python -m json.tool assets/fastfetch-config.jsonc >/dev/null
[[ -f installer-autostart.sh ]]
grep -Fq '[[ -d /run/archiso ]] || exit 0' installer-autostart.sh
grep -Fq 'Exec=/usr/local/bin/nextstep-installer-autostart' archiso-build-profile.sh
grep -Fq "memdisk([[:space:]])" archiso-build-profile.sh
grep -Fq 'systemd-imds-generator' archiso-build-profile.sh
grep -Fq 'systemd-imds-generator' install-workstation.sh

grep -qx rofi packages.txt
grep -qx conky packages.txt
grep -qx playerctl packages.txt
grep -qx mpv packages.txt
! grep -qx albert packages.txt
! grep -q 'auto_dual\|ntfsresize' nextstep-installer-backend.sh
! grep -q 'auto_dual\|automatically shrink' nextstep-setup.py
grep -Fq "'rofi -show drun'" first-login.sh
grep -Fq 'self.install_source.set_active_id("offline")' nextstep-setup.py
grep -Fq '"ntfs",' nextstep-setup.py
grep -Fq 'PinnedOnly=true' desktop-layout.sh
grep -Fq 'LockItems=true' desktop-layout.sh
grep -qx ollama packages.txt
grep -Fq '127.0.0.1:11434' nextstep-local-ai.py
grep -Fq 'https://github.com/cheahjs/free-llm-api-resources' \
  nextstep-local-ai.py
grep -Fq 'Cloud API addresses must use HTTPS' nextstep-local-ai.py
grep -Fq 'The API key stays in memory and is never saved' \
  nextstep-local-ai.py
! grep -q 'Game Overlay\|Control Center</text>\|Live Activities' \
  assets/nextstep-glass-desktop.svg
grep -Fq 'nextstep-night-desktop.svg' zz-nextstep-cinnamon.gschema.override
grep -Fq 'WhiteSur-Dark' zz-nextstep-cinnamon.gschema.override
grep -Fq 'ensure_filesystem_support btrfs' nextstep-installer-backend.sh
grep -Fq 'mount_efi_partition' nextstep-installer-backend.sh
grep -Fq 'nextstep-widgets' archiso-build-profile.sh
grep -Fq 'nextstep-widgets' install-workstation.sh
grep -Fq '/etc/xdg/conky/nextstep' nextstep-widgets.sh
grep -Fq 'nextstep-live-wallpaper' archiso-build-profile.sh
grep -Fq 'nextstep-live-wallpaper' install-workstation.sh
grep -Fq 'mpv' nextstep-live-wallpaper.py
grep -Fq 'nasa-aurora.webm' NASA-LIVE-WALLPAPERS.txt
test -s assets/live-wallpapers/nasa-aurora.webm
test -s assets/live-wallpapers/nasa-grace-water.webm
test -s assets/live-wallpapers/nasa-amazon.mp4
grep -Fq 'SigLevel' nextstep-installer-backend.sh

for archive in \
  vendor/WhiteSur-gtk-theme/WhiteSur-Light.tar.xz \
  vendor/WhiteSur-gtk-theme/WhiteSur-Dark.tar.xz; do
  [[ -f "${archive}" ]]
  bsdtar -tf "${archive}" | grep -qE '^WhiteSur-(Light|Dark)/gtk-3.0/'
done
grep -Fq 'GRUB_TIMEOUT_STYLE=menu' nextstep-installer-backend.sh
grep -Fq "menuentry 'Windows Boot Manager'" nextstep-installer-backend.sh

schema_dir="$(mktemp -d)"
trap 'rm -rf "${schema_dir}"' EXIT
cp zz-nextstep-cinnamon.gschema.override "${schema_dir}/"
cp /usr/share/glib-2.0/schemas/*.xml "${schema_dir}/"
glib-compile-schemas --strict "${schema_dir}"

mapfile -t packages < <(grep -Ev '^\s*(#|$)' packages.txt)
pacman -Sddp --print-format '%n' --noconfirm "${packages[@]}" >/dev/null
echo "Validated ${#packages[@]} package entries"
