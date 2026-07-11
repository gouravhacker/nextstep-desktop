# NextStep Desktop r18

Release date: 2026-06-30

## Installer repair

- Fixed the physical-installation failure reporting that vfat support was
  missing while mounting the EFI System Partition.
- Rebuilt the hidden appended UEFI partition with the same Linux kernels and
  initramfs images as the live filesystem.
- Removed the stale 7.0.12 kernels inherited from the June 18 source image.
- Added build-time byte comparisons for the hidden EFI kernel and initramfs.
- The build now stops if the hidden UEFI files differ from the live root.

## Verified versions

- UEFI boot kernel: `7.0.14-arch1-1`
- Standard module tree: `7.0.14-arch1-1`
- Zen module tree: `7.0.14-zen1-1-zen`
- `vfat` resolves to `fat.ko.zst` and `vfat.ko.zst`.

## Artifact

`NextStep-Desktop-2026.06.30-r18-EFI-Installer-Fixed-x86_64.iso`

SHA-256:

`d19f4224fa63054c823d45ab9b7968ce1ecf4d02655055c8766126f13725370e`

