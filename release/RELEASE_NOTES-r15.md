# NextStep Desktop r15

Final ISO SHA-256:
`4584f960fb75077a2b48610db8a4fb7bcea2da31f3aebd01f410bd85d25aaab6`

## Appearance

- Embeds WhiteSur Light and Dark from upstream revision
  `a83f467e4c16b1ed1c960f3d89e2472d9639477c`.
- Uses WhiteSur Light for the live desktop, graphical installer, LightDM,
  Cinnamon, GTK applications, and new installed accounts.
- Retains WhiteSur Dark as a selectable installed theme.

## Dual Boot

- Adds a visible `Install alongside Windows (dual boot)` installer option.
- Preserves the selected Windows EFI System Partition without formatting it.
- Configures a five-second startup menu.
- Uses normal Windows detection first and adds a safe EFI chainloader fallback
  when Windows Boot Manager exists but automatic probing misses it.
- Keeps systemd-boot automatic Windows entries enabled for encrypted or
  owner-key Secure Boot installations.

## Verification

- The SquashFS SHA-512 was verified before assembly.
- Visible and hidden UEFI entries use UUID `2026-06-21-10-15-00-00`.
- The hidden EFI image was extracted after patching and matched byte-for-byte.
- The exact final ISO booted to the WhiteSur graphical installer under UEFI.
- The installation page visibly displayed the alongside-Windows option.
