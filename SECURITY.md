# Security Policy

## Supported Release

Security fixes target the latest published release and the `main` branch.

## Reporting A Vulnerability

Do not open a public issue for an unpatched vulnerability involving:

- disk erasure or partition selection
- authentication or privilege escalation
- encryption keys, passwords, or Secure Boot keys
- remote code execution
- release integrity or update signing

Use GitHub's **Report a vulnerability** private advisory feature. Include the
affected version, reproduction steps, expected impact, and a proposed fix when
available. Remove passwords, keys, serial numbers, account names, and unrelated
personal data from logs.

## Release Verification

Always compare downloaded release assets with the published SHA-256 checksums.
The reconstruction scripts refuse to approve an ISO whose final hash differs
from the audited release hash.

## Security Boundaries

No generic Linux ISO can guarantee compatibility with every firmware, driver,
or Windows application. Secure Boot enrollment remains owner-controlled and
hardware-specific. Wine and Android applications should be treated as
untrusted software with access limited to necessary files.
