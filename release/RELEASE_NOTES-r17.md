# NextStep Desktop r17 Release Notes

Date: 2026-06-29

Final ISO:
`F:\iso-work\NextStep-Desktop-Release\NextStep-Desktop-2026.06.29-r17-Polished-Safe-DualBoot-x86_64.iso`

SHA256:
`87a162936d7f6a391033eb1d7c49ced067c89584811e58d43821e76ce207848b`

Size:
`6236012544` bytes

## Highlights

- Rebuilt the r17 desktop ISO with the polished NextStep desktop profile.
- Added a clean light glass wallpaper instead of the earlier fake UI wallpaper.
- Cleaned the desktop and dock layout so common apps are easier to find and duplicate launcher pins are removed.
- Added a native `NextStep AI` GTK application.
- Added local AI support through Ollama on `127.0.0.1:11434`.
- Added optional cloud AI mode with OpenAI-compatible provider presets for OpenRouter and Groq.
- Added a link from the AI app to `cheahjs/free-llm-api-resources` as a provider discovery catalog.
- Kept API keys session-only in the AI app; they are not saved to disk by the app.
- Added a dark dashboard-style desktop with top panel, bottom dock, Conky widgets, and a NextStep night wallpaper.
- Added three bundled NASA live wallpapers and a `Live Wallpaper` chooser app.
- Added `mpv` for animated wallpaper playback and `playerctl` for the desktop media widget.
- Polished the graphical installer welcome flow and removed the stray Back button from the first page.
- Kept the installer offline-first so lack of internet should not stop a normal installation.
- Added Windows-aware dual boot/manual partitioning behavior so an existing Windows EFI partition can be preserved.
- Added friendlier installer preflight errors for unsupported targets such as NTFS, FAT, and BitLocker-style Windows volumes.
- Removed obsolete memtest/memdisk boot references that caused boot warnings.
- Masked the cloud metadata generator to avoid noisy physical-machine boot errors.
- Kept signed pacman repository enforcement; the build refuses unsafe `SigLevel Never` configuration.

## Preview Images

- Installer: `F:\iso-work\NextStep-Desktop-Release\NextStep-r17-Installer-Preview.png`
- Wallpaper: `F:\iso-work\NextStep-Desktop-Release\NextStep-r17-Wallpaper-Preview.png`
- Local AI: `F:\iso-work\NextStep-Desktop-Release\NextStep-r17-AI-Local-Preview.png`
- Cloud AI: `F:\iso-work\NextStep-Desktop-Release\NextStep-r17-AI-Cloud-Preview.png`
- UEFI boot smoke screenshot: `F:\iso-work\NextStep-Desktop-Release\r17-qemu-smoke\uefi-12s.png`
- Updated UEFI smoke screenshot: `F:\iso-work\NextStep-Desktop-Release\r17-qemu-smoke-livewallpaper\uefi-12s.png`

## Live Wallpaper Assets

- `nasa-aurora.webm`: NASA SVS 31281.
- `nasa-grace-water.webm`: NASA SVS 4477.
- `nasa-amazon.mp4`: NASA SVS 3671.
- Credit file: `F:\iso-work\nextstep-desktop-github\profile\NASA-LIVE-WALLPAPERS.txt`

## Important Limits

- Secure Boot is not signed with your own machine-owner key.
- Windows kernel drivers do not run natively on Linux. Use native Linux graphics, Wi-Fi, Bluetooth, audio, and power drivers.
- Many Windows applications can run through Wine, Proton, or Bottles, but not every Windows program is guaranteed.
- Phone app support through Android compatibility layers depends on the device, kernel, graphics stack, and target app.
- Dual boot still requires care. Back up Windows first, shrink Windows from Windows Disk Management, and avoid formatting the Windows EFI/MSR/NTFS partitions.
- No operating system build can honestly be guaranteed to have zero bugs on every physical PC. This r17 build has been statically checked and smoke-tested, but hardware differences can still expose driver-specific issues.
