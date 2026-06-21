# NextStep Desktop r15 Security Scan

Scan date: 2026-06-21

## Trivy Source Scan

Aqua Security Trivy 0.71.2 scanned the complete r15 project, including the
WhiteSur vendor metadata and dual-boot changes.

- HIGH/CRITICAL vulnerabilities: 0
- HIGH/CRITICAL misconfigurations: 0
- HIGH/CRITICAL secrets: 0

Report: `trivy-nextstep-source-r15.json`

## Arch Package Audit

The package set is unchanged from r14. Trivy does not provide Arch Linux OS
advisory coverage, so the extracted pacman database was checked with
`arch-audit` 0.2.0.

- High: 3
- Medium: 18
- Low: 4
- Unknown: 1

The high advisories affect the current Arch repository versions of `pam`,
`libxml2`, and `grub`; `arch-audit --upgradable` reported no fixed package
available. The affected PAM namespace module is not enabled by this image.
These advisories remain documented and must be rechecked when Arch publishes
fixed packages.

Report: `arch-audit-nextstep-r15.json`

## Integrity

- Final ISO SHA-256:
  `4584f960fb75077a2b48610db8a4fb7bcea2da31f3aebd01f410bd85d25aaab6`
- SquashFS SHA-512:
  `585c38b481bfe65751df72d59fa773e755d52894335535904893201b1e062c059fdac9c5f369042ca97843c7808e094c0d5211ed3f64a1461738f45b862bb43b`
- WhiteSur Light archive SHA-256:
  `2635570e218afab2d34b0663287054f7b995b9f7f810e97410dcad389987d5ba`
- WhiteSur Dark archive SHA-256:
  `98ac7545ec5290b718875fdfbdd7f0f6b88126103d1eec259ec9fbf80be7b75f`
