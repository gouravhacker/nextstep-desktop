# NextStep Desktop r17 Security And Verification Report

Date: 2026-06-29

Final ISO:
`F:\iso-work\NextStep-Desktop-Release\NextStep-Desktop-2026.06.29-r17-Polished-Safe-DualBoot-x86_64.iso`

SHA256:
`87a162936d7f6a391033eb1d7c49ced067c89584811e58d43821e76ce207848b`

## Trivy Source Scan

Scanner: Aqua Trivy `0.70.0`

Report:
`F:\iso-work\nextstep-desktop-github\release\trivy-nextstep-source-r17.json`

Result:

- Vulnerabilities: `0`
- Secrets: `0`
- Misconfigurations: `0`

## Arch Package Audit

Report:
`F:\iso-work\nextstep-desktop-github\release\arch-audit-nextstep-r17.json`

Result summary:

- High: `3`
- Medium: `18`
- Low: `4`
- Unknown: `1`

High-severity upstream advisories still present at scan time:

- `pam`: AVG-2901 / CVE-2025-6020 class arbitrary filesystem access issue.
- `libxml2`: AVG-2898 denial-of-service class issues.
- `grub`: AVG-2762 multiple upstream issues.

`arch-audit --upgradable --json` returned no fixed package upgrades available at the time of the scan. These items should be rechecked when Arch publishes patched packages.

## Integrity Checks

- Final ISO exists and has the expected SHA256 hash.
- Final SquashFS payload was extracted from the ISO and compared byte-for-byte with the built `airootfs-new.sfs`: pass.
- External ISO boot payloads were compared against the built root payloads: pass.
- Compared `nextstep-setup.py` source with installed `/usr/local/bin/nextstep-setup`: pass.
- Compared `nextstep-local-ai.py` source with installed `/usr/local/bin/nextstep-local-ai`: pass.
- `mpv`, `conky`, `playerctl`, `cinnamon`, `plank`, `rofi`, and `ollama` package integrity checks reported `0` missing files.
- `/opt/nextstep-os/validate-profile.sh` completed and validated `167` package entries.
- Bundled NASA live wallpaper clips are present in `/usr/share/nextstep/live-wallpapers`.

Final SquashFS SHA512:
`b1250d96440eb3a8e8d1f7184411d15e960b7faeb93454401909829c3a921af0a640fa277e8969a2aa427e49fb4a773397a381edb2ff279f1090f0fd1fd78cfe`

## Boot Smoke Tests

UEFI smoke screenshot:
`F:\iso-work\NextStep-Desktop-Release\r17-qemu-smoke-livewallpaper\uefi-12s.png`

Live serial boot log:
`F:\iso-work\NextStep-Desktop-Release\r17-qemu-smoke\live-serial-final.log`

Observed result:

- UEFI boot menu appears.
- Live system reaches `nextstep-live login:`.
- No markers found for `/init: not found`.
- No markers found for `systemd-imds-generator`.
- No markers found for `[FAILED]`.
- No markers found for `Failed to start`.
- No markers found for dependency failure, emergency mode, or kernel panic.

## Security Position

This build is stronger than the previous iterations: it keeps signed package verification, removes obsolete boot hooks, avoids storing AI cloud API keys, and passes source scanning. It is not a mathematically perfect security build because Secure Boot is not signed with the user's MOK and several upstream package advisories remain without available fixed Arch packages.
