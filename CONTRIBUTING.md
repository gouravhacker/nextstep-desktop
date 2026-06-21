# Contributing

Thank you for helping improve NextStep Desktop.

## Good First Contributions

- Test the live ISO on real hardware and submit a hardware report.
- Improve installer error messages and recovery paths.
- Add safe hardware detection without vendor-specific assumptions.
- Reduce boot time, memory use, or desktop latency with measured evidence.
- Improve documentation, accessibility, and translations.

## Workflow

1. Search existing issues and discussions.
2. Open an issue before large behavioral or architectural changes.
3. Fork the repository and create a focused branch.
4. Keep changes scoped and preserve existing security protections.
5. Run the validation commands documented in `docs/BUILDING.md`.
6. Submit a pull request explaining behavior, testing, and hardware impact.

## Engineering Rules

- Do not disable firewall, AppArmor, encryption, or integrity controls to gain
  benchmark points.
- Do not add proprietary files unless redistribution is explicitly permitted.
- Do not copy code, branding, artwork, or binaries from macOS or Windows.
- Prefer upstream packages and documented configuration over binary blobs.
- Treat disk partitioning, bootloaders, encryption, and Secure Boot as
  high-risk code requiring focused tests.
- Never commit credentials, signing keys, account data, or private logs.

By contributing, you agree that your contribution is licensed under the
repository's GPL-3.0-or-later license.
