# GlassOS Infinity Status

This file separates completed work from design targets.

## Implemented in the r20 release candidate (GlassOS Infinity)

- Arch Linux live system with Linux 7.0.14 and Linux Zen 7.0.14 kernels.
- Btrfs installation, LUKS2 encryption, Snapper snapshots, GameMode, Wine
  Staging, Steam, PipeWire, Vulkan multi-driver support.
- Offline graphical installer and explicit dual-boot path with Back-button
  visibility and primary-button alignment fixes applied.
- Windows/BitLocker/data-partition filtering in the installer.
- WhiteSur-based light desktop, glass-gradient wallpaper, one pinned dock
  entry per app, Plank dock, rofi Spotlight-style launcher.
- Native AI chat GUI with user-scoped Ollama as the local default.
- Opt-in OpenAI-compatible cloud mode with HTTPS-only endpoints, session-only
  API keys, OpenRouter/Groq presets, and a maintained free-provider directory.
- AppArmor, firewalld, auditd, kernel hardening, Secure Boot preparation.
- Signed package installation, Trivy source scan, and Arch package audit.
- ISO boot kernels aligned with rootfs (7.0.14), intel-ucode reinstalled,
  memtest packages removed cleanly, Ollama data directory preserved.
- QEMU UEFI boot test passed (systemd-boot menu, live login prompt reached).
- Source and rootfs security scans clean (0 HIGH/CRITICAL Trivy findings).
- All packages pass `pacman -Qk` file-integrity checks.
- Custom Rust compositor (`infinity-compositor-core`) compiled inside the chroot and installed in `/usr/local/bin`.
- App Center integration: App Center launcher (`glassos-app-center.desktop`) and shared theme/data/design/docs tree (`/usr/share/glassos`) packaged into the live system.

## Partially implemented

- Snapshot rollback exists at the system layer but needs a complete recovery UI.
- Hardware profiles exist but need measured per-device validation.
- Search covers applications, commands, and windows; indexed content providers
  are not yet integrated.
- Android uses Waydroid where supported; compatibility varies by hardware/app.
- Performance scheduling scripts exist (smart-priority, scheduler-control,
  gaming-mode) but use deterministic policies only, not ML prediction.

## Not yet implemented

- KDE Plasma Wayland reference image.
- Clear Glass / Liquid Glass design system (requires KDE/KWin, not Cinnamon).
- Atomic image-style deployments.
- Rust permission broker for AI actions.
- Voice assistant and encrypted AI memory.
- Universal timeline and cross-device continuity.
- New Vulkan compositor or kernel scheduler.
- Published cross-OS benchmark results on reference hardware.
- Native Qt 6 applications (Settings, Files, Terminal, AI Hub, etc.).
- HDR, DLSS, FSR, XeSS support (requires Wayland compositor + driver work).

No release should claim these unfinished capabilities.
