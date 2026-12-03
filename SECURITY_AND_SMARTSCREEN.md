# Windows download safety, Defender and Chrome SmartScreen

This project does not disable, bypass, or weaken Microsoft Defender, Windows SmartScreen,
Chrome Safe Browsing, or antivirus checks. A legitimate installer cannot guarantee that
security products will never show a warning: reputation systems make their own decisions.

## Recommended legitimate release process

1. Build from the public source using the checked-in GitHub Actions workflow.
2. Scan the release artifact with reputable antivirus engines before distribution.
3. Publish from a stable GitHub repository and use consistent product/publisher metadata.
4. Obtain a code-signing certificate from a trusted certificate authority/company identity
   provider. Protect the private key and never commit it to Git.
5. Add GitHub Actions repository secrets `PFX_BASE64` (base64-encoded PFX) and
   `PFX_PASSWORD`. The workflow will Authenticode-sign the application EXE and installer.
6. Timestamp signatures and verify them with Windows file Properties > Digital Signatures
   or `signtool verify /pa /v <file>`.
7. Publish SHA-256 checksums and release notes. Do not ask customers to disable antivirus.
8. If a clean, signed build is incorrectly detected, submit the exact file to Microsoft
   Security Intelligence for analysis and to the relevant browser/security vendor for review.

An Authenticode signature identifies the publisher and protects file integrity. It does not
certify that software is harmless and does not guarantee immediate SmartScreen reputation.
Unsigned new applications may still show reputation warnings until trust/reputation develops.

## GitHub Actions setup

- Push this project to a GitHub repository.
- Open Actions and run `Build Windows Installer`, or push a tag such as `v0.2.0`.
- Download the `Universal-Billing-Windows-Installer` artifact from the workflow run.
- For a version tag, the workflow also attaches the installer and checksum to a GitHub Release.
