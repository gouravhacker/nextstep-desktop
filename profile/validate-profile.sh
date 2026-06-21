#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
for file in *.sh; do
  bash -n "${file}"
done
python -m py_compile nextstep-setup.py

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
