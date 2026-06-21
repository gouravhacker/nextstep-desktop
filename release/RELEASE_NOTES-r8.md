# NextStep Desktop r8

This is the recommended physical-PC release for current 64-bit UEFI systems.

## Fixed

- Replaced the installer failure previously shown as `unexpected error on line
  520` with retrying, hardware-tolerant final unmount and encrypted-mapper
  cleanup.
- Removed Syslinux from the modern UEFI image, eliminating Rufus's incompatible
  Syslinux download prompt for this release.
- Regenerated and audited the complete UEFI systemd-boot payload.

## Desktop

- Added visible launchers for Applications, Files, Firefox, App Store, Control
  Center, Windows Apps, and Hardware Drivers.
- Enabled Computer, Home, Trash, and connected-volume desktop icons.
- Expanded the bottom-panel favorites for common applications.

## Verification

- One UEFI El Torito boot entry
- No Syslinux package or boot files
- Embedded root filesystem checksum passed
- Installer and desktop scripts matched reviewed source byte-for-byte
- Final Windows copy hash matched the audited builder image
- Final ISO reached the graphical installer and icon-first desktop in a UEFI
  boot test

## Download

GitHub release files are limited to 2 GiB, so download all three `.partNN`
assets and a reconstruction script. The script verifies the final ISO SHA-256:

`ae357550b3f6c7b637c687ae34d4e75d51b4ae8b86f6c11de2cae1c18cc61df5`
