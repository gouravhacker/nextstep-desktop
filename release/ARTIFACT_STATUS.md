# NextStep Desktop Artifact Status

Last verified: 2026-06-30

## Current Source State

The repository contains the complete r17 release work:

- embedded graphical installer autostart restored
- installer Back-button visibility and primary-button alignment fixed
- WhiteSur Light/Dark offline theme integration
- safe Windows-preserving dual-boot flow (no auto-shrink)
- `rofi` Spotlight-style launcher replaces the unavailable `albert` package
- USB writer hardened with ISO hash verification and exact device matching
- native local AI chat GUI with user-scoped Ollama (127.0.0.1 only)
- opt-in cloud AI mode (OpenRouter, Groq presets, HTTPS-only, session-only keys)
- kernel 7.0.14 boot-file alignment fix (ISO boot kernels match rootfs)
- intel-ucode reinstall and memtest package cleanup for clean `pacman -Qk`
- Ollama empty data directory preserved for clean package integrity
- signed package enforcement (build refuses `SigLevel = Never`)
- Trivy source scan and Arch Security Tracker package audit

## Current Release Candidate

| Field | Value |
| --- | --- |
| File | `NextStep-Desktop-2026.06.30-r20-GlassOS-Infinity-AppCenter-EFI-x86_64.iso` |
| SHA-256 | `24298b072c60e33d026d105285e1887794ffb92d3cbdba1a5e9f965f53c70d55` |
| Size | ~6.8 GiB |
| Kernel | 7.0.14-arch1-1 (linux-zen) |
| Volume label | `NEXTSTEP_202606` |
| QEMU UEFI boot | Passed — systemd-boot menu, live login prompt reached |
| Trivy source | 0 HIGH/CRITICAL findings |
| `pacman -Qk` | All packages pass file-integrity checks |
| Arch audit residual | 3 upstream HIGH advisories with no fix available (pam, libxml2, grub) |
| Status | **Release candidate (with AppCenter & Rust Compositor) — awaiting hardware validation** |

## Local ISO Inventory

The following ISO files are currently present in
`F:\iso-work\NextStep-Desktop-Release`:

| File | SHA-256 | Status |
| --- | --- | --- |
| `NextStep-Desktop-2026.06.30-r20-GlassOS-Infinity-AppCenter-EFI-x86_64.iso` | `24298b072c60e33d026d105285e1887794ffb92d3cbdba1a5e9f965f53c70d55` | **Current release candidate (GlassOS)** |
| `NextStep-Desktop-2026.06.30-r19-GlassOS-Infinity-EFI-x86_64.iso` | `3f39f122ff0c3808e777a9380fecc7381640cea737cf6631c911da262929e4aa` | Superseded by r20 |
| `NextStep-Desktop-2026.06.30-r18-EFI-Installer-Fixed-x86_64.iso` | `bf11edc27556d6eaaaeece104c1d52acde5570690205e89b4a328fcc6659d4aa` | Intermediate build |
| `NextStep-Desktop-2026.06.29-r17-Polished-Safe-DualBoot-x86_64.iso` | `9ea82750c407fca37b36573d1f497fc135b11fbb3869a07c946dd02889af6fec` | Legacy NextStep style |
| `NextStep-Desktop-2026.06.22-r16-Embedded-Installer-UEFI-x86_64.iso` | `c6c219914aec25b9890c487c43d20d7077ea0600e70dcb2108ed5cade089e7ab` | Legacy NextStep style |
| `NextStep-Desktop-2026.06.18-r11-Style-Performance-UEFI-x86_64.iso` | `7890aa8624b9133cc72c6ed68af404d33ee80cf0de5f38a075aca19225da94ff` | Legacy source image for remastering |
| `NextStep-Desktop-2026.06.16-r10-Visual-UEFI-x86_64.iso` | `ae20a489c1ab7f919c907632fa8c9ebe1e62f5eb07c40562c821b6ed0b2a9b4b` | Legacy archive |
| `NextStep-Desktop-2026.06.16-r9-UEFI-Installer-Fixed-x86_64.iso` | `e5cd82a3cb1bed7ba4fc83dd48b22b3a4370406cb96881b3bc696efafd801724` | Legacy archive |
| `NextStep-Desktop-2026.06.15-r8-UEFI-x86_64.iso` | `ae357550b3f6c7b637c687ae34d4e75d51b4ae8b86f6c11de2cae1c18cc61df5` | Legacy archive |

## Missing Local Artifacts

The following outputs are referenced in repository history but are not
currently present in the local release folder:

- rebuilt `r14` and `r15` ISOs (source changes exist, ISOs were not preserved)
- installer preview images named `NextStep-r10-Installer-Preview.png`
  and `NextStep-r11-Installer-Preview.png`

## Publishing Rule

The r17 ISO is the current release candidate. Do not publish or write a
production USB from the legacy `r8` through `r16` images. The r17 image
contains the repaired installer, kernel-aligned boot files, native local AI,
and signed-package enforcement.

Before marking r17 as stable, complete physical hardware boot testing on at
least one UEFI machine to validate the graphical desktop, dock, installer
autostart, and AI client.
