# Phase 7 — QA, Packaging and Release

## Platform targets
- Windows 10/11 desktop installer.
- Android APK/AAB.
- Web build only after browser persistence and scanner/printer limitations are explicitly tested.

## Release pipeline
- Pin Flutter channel/version and dependency lockfile.
- Generate Drift code.
- Run formatter, analyzer and unit/widget/integration tests.
- Build release binaries.
- Package Windows runtime files with Inno Setup.
- Generate SHA-256 checksums and attach release notes.
- Optional Authenticode signing using protected GitHub Actions secrets.

## Security and reputation
Do not disable Defender, SmartScreen, browser download protection or antivirus. No build can guarantee zero warnings. Use a legitimate code-signing certificate, stable publisher identity, reproducible releases, checksums and Microsoft's false-positive submission process when appropriate.

## Release gate
Do not publish a production release until billing, GST, inventory, accounting, backup/restore, printer and scanner tests pass on real target hardware. Verify upgrade/migration from the previous release and preserve user data on uninstall.
