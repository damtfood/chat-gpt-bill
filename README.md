# Universal Billing & Inventory Management — Phase 1 (Foundation)

Offline-first POS foundation built with Flutter, Riverpod, GoRouter and
SQLite (Drift). Nothing is sent to the internet; all data stays on the device.

## Status

Phase 1 source is complete but **not yet compiled or analysed**. The build
environment used to write it could not download the Flutter SDK or pub.dev
packages. Run the steps below on your PC; Phase 1 is only "done" when
`flutter analyze` and `flutter test` are clean there.

What was verified without Flutter: every file parses, and the password-hashing
code passes standard PBKDF2-HMAC-SHA256 test vectors on the real `crypto`
package.

## What Phase 1 contains

| Area | Details |
| --- | --- |
| Database | Drift/SQLite, schema v1: roles, permissions, role_permissions, users, business_settings, audit_logs, login_attempts. Foreign keys on, indexes, unique constraints, transactional writes, seeded system roles (Admin, Manager, Cashier, Staff) |
| Persistence | SQLite file in the app-support folder (Windows/Android); WebAssembly SQLite stored in the browser (web) |
| Auth | First-run owner setup, username/password sign-in, salted PBKDF2 hashes, lockout after 5 failures in 10 minutes, login history, permission-checked routes |
| Navigation | GoRouter with auth/permission redirects, sidebar on desktop, drawer on phones, Ctrl+1/Ctrl+2 shortcuts |
| Dashboard | Live figures from the database (active users, sign-ins, failed sign-ins, recorded actions), recent activity, business-details checklist. Sales/stock/finance figures arrive with their tables in Phases 2-4 |
| Settings | Business profile, GSTIN (format-validated), invoice prefix and next number, financial year, decimals, default GST/unit/payment, thermal width, invoice template, negative-stock control, English/Tamil, light/dark/system theme. Every change is audit-logged |

Not in Phase 1 (planned): business logo upload (Phase 3, with invoices), user
management screens (Phase 6), backup/restore (Phase 6).

## Set up and run

Prerequisites: Flutter 3.24 or newer.

```bash
# 1. In this folder, add the platform runners (keeps lib/ and pubspec.yaml)
flutter create --platforms=windows,android,web --project-name universal_billing .
#    flutter create adds test/widget_test.dart, which does not apply here:
rm test/widget_test.dart            # Windows: del test\widget_test.dart

# 2. Dependencies and generated database code
flutter pub get
dart run build_runner build --delete-conflicting-outputs

# 3. Check
flutter analyze
flutter test

# 4. Run
flutter run -d windows
flutter run -d <android-device-id>
flutter run -d chrome          # needs the two web files below
```

### Web only: two extra files

Drift's web database needs `sqlite3.wasm` and `drift_worker.js` inside `web/`.
Download them from the releases pages linked in the Drift documentation
(https://drift.simonbinder.eu/platforms/web/) and place them in `web/`.

### Tests need SQLite on the host

`flutter test` runs against a real SQLite library.

- Linux/WSL: `sudo apt install libsqlite3-dev`
- Windows: download `sqlite3.dll` from sqlite.org and place it next to the
  project root (or on PATH)
- macOS: preinstalled

## Where data lives

- Windows: `%APPDATA%\<company>\universal_billing\universal_billing\billing.sqlite`
  (inside the app-support directory returned by `path_provider`)
- Android: the app's private storage
- Web: browser storage for the site origin

## Folder structure

```
lib/
  main.dart, app.dart
  core/
    database/   tables, AppDatabase, connections (native/web), audit service
    security/   password hasher, permission catalogue and role grants
    router/     GoRouter config, app shell
    l10n/       English/Tamil strings
    theme/ widgets/ format/
  features/
    auth/       repository, controller, login/setup/splash pages
    dashboard/  repository, page
    settings/   repository, page
test/           hashing, schema/seed, auth, settings, dashboard, persistence
```

New phases add folders under `lib/features/` and new tables to
`lib/core/database/tables.dart` with a `schemaVersion` bump and migration step.

## Notes for later phases

- Hashing uses 25,000 PBKDF2 iterations (~0.1 s on desktop). The count is stored
  in each hash, so it can be raised without locking anyone out.
- `next_invoice_number` can currently be edited freely. Phase 3 will restrict it
  so it can never fall below the last issued invoice number.
- Phase 6 adds an automatic backup before every schema migration.

## Windows installer and GitHub Actions

This repository includes `.github/workflows/windows-release.yml` and an Inno Setup
installer definition. Push the project to GitHub, then run the **Build Windows Installer**
workflow from the Actions tab. It runs dependency resolution, Drift code generation,
`flutter analyze`, tests, builds the Windows release and packages all runtime files into
`dist/Universal-Billing-Setup-x64.exe`.

You can also build locally on Windows with Flutter and Inno Setup 6 installed:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build_windows_installer.ps1
```

The installer uses a per-user installation location and intentionally leaves the user's
AppData database and backups intact when the application is uninstalled.

Read [SECURITY_AND_SMARTSCREEN.md](SECURITY_AND_SMARTSCREEN.md) for legitimate signing,
release and false-positive handling. No workflow can guarantee that Defender, SmartScreen
or Chrome will never warn; do not disable or bypass those protections.
