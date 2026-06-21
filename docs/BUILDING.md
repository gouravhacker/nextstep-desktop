# Building

Build on a current Arch Linux system or an Arch Linux builder with `archiso`
installed. Do not build the filesystem directly on Windows because Linux
ownership, permissions, symlinks, devices, and systemd units must be preserved.

```bash
sudo pacman -Syu --needed archiso git
git clone REPOSITORY_URL
cd nextstep-desktop/profile
sudo NEXTSTEP_UEFI_ONLY=1 ./archiso-build-profile.sh
```

The build script creates a custom Archiso profile. Run `mkarchiso` using the
profile path printed by the script.

## Validation

Before publishing:

```bash
bash -n ./*.sh
python -m py_compile nextstep-setup.py
shellcheck ./*.sh
```

Also verify:

- the ISO has one UEFI El Torito boot entry
- no Syslinux package or boot file is present in the UEFI release
- `airootfs.sha512` validates
- the embedded installer matches the reviewed source
- all desktop launchers are executable
- the live ISO reaches the graphical installer on UEFI firmware

Physical installation tests should use a dedicated test disk. Never point an
automated installer test at a disk containing important data.
