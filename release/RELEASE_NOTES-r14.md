# NextStep Desktop r14

Final ISO SHA-256:
`66563a29efb4df70dfc36b0e9af3e0c052b6fb071765c61318b5904e1583fc24`

## Security And Integrity

- Audited project sources with Aqua Security Trivy 0.71.2. Trivy reported no
  HIGH/CRITICAL vulnerabilities, misconfigurations, or secrets in the source.
- Audited the extracted Arch package database with `arch-audit` because Trivy
  does not provide Arch Linux OS advisory coverage.
- Added the r14 ISO SHA-256 to release manifests.
- Updated the GRUB environment version to `2026.06.20`.
- Regenerated the ISO filesystem UUID and matching systemd-boot arguments.
- Removed the broken Memtest86+ entry because no Memtest EFI payload is shipped.

## Installer

- Embeds the corrected installer directly in the ISO.
- Supports automatic online or offline-from-USB installation.
- Adds `Dual boot / keep Windows`, preserving the selected EFI System Partition
  and formatting only the selected Linux root partition.
