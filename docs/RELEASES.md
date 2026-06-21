# Release Process

1. Validate scripts and schemas.
2. Build the UEFI ISO from a clean Archiso profile.
3. Verify the embedded root filesystem and installer source.
4. Boot-test the exact final ISO under UEFI.
5. Calculate the full ISO SHA-256.
6. Split the ISO into release assets smaller than GitHub's 2 GiB limit.
7. Publish part checksums, reconstruction scripts, and the final ISO checksum.
8. Re-download and reconstruct once before marking the release stable.

Release signing and Secure Boot signing keys must never be stored in this
repository.
