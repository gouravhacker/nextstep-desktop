# Physical Installation

## Requirements

- 64-bit UEFI PC
- 8 GB or larger USB drive
- A complete backup of important files
- Internet access is optional; the installer can copy the embedded live system

## Download And Reconstruct

Download all numbered ISO parts and `reassemble-nextstep.ps1` from the same
GitHub release into one folder. In PowerShell, run:

```powershell
powershell -ExecutionPolicy Bypass -File .\reassemble-nextstep.ps1
```

Do not continue unless the script prints `ISO verification passed`.

## Create The USB

1. Open Rufus.
2. Select the reconstructed ISO.
3. Choose `GPT` and `UEFI (non CSM)`.
4. Choose DD Image mode when Rufus offers ISO or DD mode.
5. Wait for Rufus to report Ready and eject the USB safely.

The current UEFI image has no Syslinux payload. Rufus should not request
Syslinux downloads for this release.

## Install

1. Open the computer's firmware boot menu.
2. Choose the `UEFI` entry for the USB drive.
3. Select `NextStep Desktop (x86_64, UEFI)`.
4. Connect to Wi-Fi or Ethernet if you want current online packages. Offline
   installation from the USB is supported.
5. Open the graphical installer and review the selected disk carefully.
6. Whole-disk mode erases the selected disk.
7. To keep Windows, choose `Install alongside Windows (dual boot)`. Before booting the USB,
   shrink the Windows partition in Windows Disk Management and create or leave
   unallocated space for NextStep.
8. In dual-boot mode, select the prepared Linux root partition and the existing
   EFI System Partition. The installer formats only the selected Linux root
   partition and preserves the EFI partition. At startup, NextStep's boot menu
   waits five seconds and offers Windows Boot Manager when Windows is present.
9. Create the user account and use a separate strong encryption passphrase.
10. Wait for completion, reboot, and remove the USB.

Secure Boot may need to remain disabled for the first live boot. The installed
system can prepare owner-controlled keys for later enrollment.
