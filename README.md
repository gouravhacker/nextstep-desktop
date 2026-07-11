# NextStep Desktop

NextStep Desktop is a community-built Arch Linux desktop focused on a polished
graphical installer, strong security defaults, responsive gaming performance,
and practical compatibility with Linux, Windows, and Android applications.

![NextStep Desktop](docs/assets/desktop-preview.png)

## Highlights

- Graphical physical-PC installer with whole-disk and Windows-preserving dual-boot modes
- WhiteSur Light and Dark GTK/Cinnamon themes embedded for offline installation
- Five-second startup menu with Windows Boot Manager detection on dual-boot PCs
- Cinnamon desktop with an icon-first application layout
- Linux ZEN, GameMode, Gamescope, MangoHud, Vulkan, and controlled background work
- LUKS2, AppArmor, firewalld, audit tooling, USBGuard, and Secure Boot preparation
- Wine Staging, Winetricks, DXVK/VKD3D tooling, Lutris, and Protontricks
- Waydroid support for compatible Android applications
- Native Linux graphics-driver detection and firmware-update tooling
- Btrfs/Snapper-aware update and rollback workflow

## Download

Download the latest release from the repository's **Releases** page.

The source tree contains the repaired r15-era installer, theme, and dual-boot
work, but the only local ISO artifacts currently present in
`F:\iso-work\NextStep-Desktop-Release` are legacy `r8` through `r11` images.
Those older images are preserved for reference and checksum verification only.
A corrected current ISO must be rebuilt from this repository before publishing
or writing a new installer USB.

See [release/ARTIFACT_STATUS.md](release/ARTIFACT_STATUS.md) for the current
local artifact inventory and verified hashes.

GitHub limits each release asset to 2 GiB, so the physical-install ISO is
published as three numbered parts. Download every part plus
`reassemble-nextstep.ps1`, then run:

```powershell
powershell -ExecutionPolicy Bypass -File .\reassemble-nextstep.ps1
```

The script reconstructs the ISO and verifies its SHA-256 checksum before
reporting success. See [Physical installation](docs/INSTALLATION.md).

## Build From Source

The complete Archiso profile and NextStep utilities are in [`profile/`](profile/).
Build instructions are in [docs/BUILDING.md](docs/BUILDING.md).

## Community

- Use **Discussions** for ideas, questions, screenshots, and hardware tips.
- Use **Issues** for reproducible bugs and hardware compatibility reports.
- Read [CONTRIBUTING.md](CONTRIBUTING.md) before sending a pull request.
- Follow the [Code of Conduct](CODE_OF_CONDUCT.md).
- Security problems must follow [SECURITY.md](SECURITY.md).

## Support The Project

Community support helps fund test hardware, storage, signing infrastructure,
and release bandwidth.

[![Donation QR](docs/assets/donation-qr.jpeg)](docs/DONATE.md)

Open [docs/DONATE.md](docs/DONATE.md) for the full-size QR and safety guidance.

## Project Boundary

NextStep Desktop is an independent Linux project. It is not Apple macOS,
Microsoft Windows, NeXTSTEP, or Garuda Linux, and it does not include their
proprietary operating-system code. Third-party software, names, and trademarks
remain the property of their respective owners.

## License

Original NextStep Desktop source in this repository is licensed under
GPL-3.0-or-later. Bundled and downloaded third-party components retain their
own licenses. See [NOTICE.md](NOTICE.md).
