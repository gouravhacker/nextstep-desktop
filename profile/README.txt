NextStep Productivity Profile for Arch Linux
============================================

This ISO is an Arch Linux install medium with an added workstation profile.

Important boundary:
- It does not include Apple macOS, XNU, Aqua, AppKit, Quartz, or NeXTSTEP code.
- The goal is an open Linux workstation inspired by the best parts of those systems:
  responsive UI, clean defaults, strong keyboard workflow, broad software reach,
  and practical power-user control.

Design goals
------------
1. Smooth and efficient
   - Linux ZEN kernel option for desktop responsiveness.
   - GPU-composited Cinnamon/Muffin desktop based on the supplied Garuda ISO.
   - PipeWire audio stack.
   - zram swap to reduce stalls under memory pressure.
   - power-profiles-daemon for laptop and desktop performance profiles.
   - systemd-oomd with protected interactive slices during memory pressure.
   - RealtimeKit policy for low-latency PipeWire audio.
   - Optional supervised scx_lavd scheduling for interactive and gaming loads.

2. Versatile like Windows
   - Flatpak support for app reach.
   - Wine and Winetricks for many Windows applications.
   - Preinstalled Lutris and optional Bottles via Flatpak for managed prefixes.
   - Docker/Podman developer containers.
   - NTFS, exFAT, SMB, printing, scanning, Bluetooth, and archive tools.

3. Maximum productivity
   - Cinnamon menu/search with a focused keyboard workflow.
   - Visible desktop launchers for Applications, Files, Firefox, App Store,
     Control Center, Windows Apps, and Hardware Drivers.
   - An expanded bottom panel keeps the most-used applications one click away.
   - Nemo, Xed, GNOME Terminal, Xreader, and practical desktop utilities.
   - LibreOffice, Firefox, Thunderbird, and practical desktop utilities.
   - Developer tools, including VS Code OSS, are available as an optional bundle.
   - Sensible services enabled by default.

4. Defense in depth
   - LUKS2 encrypted system volume with a separate disk passphrase.
   - Owner-controlled Secure Boot keys and signed unified kernel images.
   - Automatic re-signing after kernel, boot loader, and systemd updates.
   - AppArmor, firewalld, audit, arch-audit, and USBGuard tooling.
   - Hardened sysctl, SSH, core-dump, and uncommon protocol defaults.
   - High-risk services remain disabled until explicitly needed.

5. Phone applications without CPU emulation
   - Waydroid uses the Linux host kernel and an LXC container.
   - Linux ZEN supplies the binder support required by Android.
   - Cage provides a nested Wayland session when Cinnamon runs on X11.
   - Android apps can run in individual desktop windows after initialization.
   - NextStep Control Center centralizes appearance, input, scaling, power,
     optional apps, Android, updates, security, and accessibility.
   - Balanced, performance, and accessibility presets provide safe one-click
     starting points while leaving every Cinnamon setting editable.
   - Familiar Features maps common Windows workflows to open implementations:
     snapping, search, clipboard history, phone connection, task monitoring,
     backup, restore, malware scanning, app store, Wine, virtual machines,
     remote desktop, gaming mode, printing, sharing, and accessibility.
   - Large or background-service features remain opt-in to preserve speed,
     privacy, battery life, and a low-bloat default installation.
   - Gaming Mode switches to the performance power profile, disables desktop
     animation overhead, enables fullscreen compositor bypass, and pauses
     update, snapshot cleanup, and trim timers until normal mode is restored.
   - GameMode, fast lz4 zram, bounded shader caches, high map limits, Linux ZEN,
     Vulkan, and low-weight background slices improve frame-time consistency.
   - The Control Center can opt into latency-aware sched_ext scheduling. Linux
     ZEN remains the default and automatic fallback.
     Firewall, AppArmor, and auditing remain enabled during gaming.
   - Windows Apps installs supported EXE/MSI programs into separate Wine
     environments with Wine Staging, Winetricks, DXVK/VKD3D setup, and Lutris.
   - Hardware Drivers detects Intel, AMD, or NVIDIA graphics and installs native
     Linux Mesa/Vulkan/vendor packages. Windows kernel drivers are unsupported
     and are never installed through Wine.
   - The graphical installer supports clean whole-disk installation and
     alongside/manual installation using existing root and EFI partitions.
   - Existing EFI contents are preserved, Windows is detected for GRUB where
     applicable, and systemd-boot automatically exposes Windows on shared UEFI
     system partitions.
   - Final disk unmount and encrypted-mapper cleanup is retried and can safely
     use lazy detach when physical hardware keeps a completed mount briefly
     busy. Cleanup no longer reports a completed deployment as a line-number
     installation failure.

Physical installation images
----------------------------
- The recommended image for current PCs is UEFI-only and uses systemd-boot.
  It contains no Syslinux boot files, so Rufus does not need to download a
  different Syslinux release.
- A separate legacy BIOS/UEFI image is retained only for older computers that
  cannot boot in UEFI mode.
- Back up important files before installation. Whole-disk mode erases the
  selected disk; alongside/manual mode requires prepared root and EFI
  partitions.

Files in this folder
--------------------
packages.txt
  Preinstalled package set for the full workstation image.

install-workstation.sh
  Run on an installed Arch system to apply the productivity profile.

archiso-build-profile.sh
  Run from a Linux/Arch build environment to create a true custom live ISO profile.

tuning-notes.txt
  Kernel, desktop, and service tuning notes.

SECURITY.txt
  Threat model, secure installation requirements, and verification commands.

security-hardening.sh
  Applies the recoverable security baseline to an installed Arch system.

performance-tuning.sh
  Applies compositor, GPU, input, memory, and scheduling defaults.

GARUDA-GUI.txt
  Documents the GUI import and the limits of portable macOS-like behavior.

WINDOWS-WORKFLOW.txt
  Documents the original setup workflow inspired by the supplied Windows ISO.

android-setup.sh / android-launch.sh
  Initialize and launch the Android application container.

Next step
---------
For real root filesystem customization, build from Linux/WSL/VM using archiso.
Pure Windows can safely rewrite boot labels and add files, but it is not the
right place to rebuild a Linux root filesystem with package ownership, symlinks,
permissions, users, and systemd units.
