# NextStep Desktop r14 Security Scan

Scan date: 2026-06-21

## Tools

- Aqua Security Trivy 0.71.2
- Arch Linux `arch-audit` 0.2.0

The Windows and Linux Trivy release binaries were obtained from Aqua
Security's GitHub release and verified against the published checksums.

## Trivy Source Scan

Target: the complete NextStep Desktop repository.

- HIGH/CRITICAL vulnerabilities: 0
- HIGH/CRITICAL misconfigurations: 0
- HIGH/CRITICAL secrets: 0

Report: `trivy-nextstep-source-r14.json`

## Arch Package Audit

Trivy does not list Arch Linux among its supported OS vulnerability sources,
so the extracted ISO pacman database was also checked with `arch-audit`.

- High: 3
- Medium: 18
- Low: 4
- Unknown: 1

High advisories:

| Package | Installed/current Arch version | Advisory |
| --- | --- | --- |
| pam | 1.7.2-2 | CVE-2025-6020 |
| libxml2 | 2.15.3-1 | CVE-2025-6170, CVE-2025-49794, CVE-2025-49795, CVE-2025-49796 |
| grub | 2:2.14-1 | AVG-2762 GRUB issue group |

All three packages match the current configured Arch repository versions, and
`arch-audit --upgradable` reports no fixed package currently available. The PAM
`pam_namespace` module is not enabled by the ISO's PAM service configuration.
These advisories must be rechecked when Arch publishes fixed packages.

Report: `arch-audit-nextstep-r14.json`

## Boot And Integrity Fixes

- r14 SHA-256 added to the release manifest.
- GRUB version updated to `2026.06.20`.
- ISO creation UUID and both visible and hidden EFI loader entries use
  `2026-06-20-14-30-00-00`.
- Missing Memtest86+ entry removed from GRUB and systemd-boot.
- r14 booted to the graphical installer under UEFI after these fixes.
