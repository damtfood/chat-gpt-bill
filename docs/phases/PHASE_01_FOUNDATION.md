# Phase 1 — Foundation (source included)

## Scope
- Flutter project structure and shared theme
- App navigation and responsive desktop/mobile shell
- Local SQLite database foundation using Drift
- First-run owner setup and local login
- Password hashing and login lockout
- Roles/permissions foundation
- Business profile and application settings
- Dashboard foundation and audit log

## Acceptance criteria
- App starts without internet access.
- First-run owner can be created locally.
- Login works after app restart.
- Invalid login attempts are rate-limited/locked out.
- Settings persist after restart.
- Role and permission checks are enforced by route/actions, not merely hidden UI.
- Audit records are written for sensitive changes.
- Database migrations preserve existing data.

## Verification
Run `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `flutter analyze`, and `flutter test`. Then run `flutter build windows --release` on Windows.
