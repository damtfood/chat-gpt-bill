# Claude AI — Phase-by-Phase Implementation Prompt

You are continuing an existing Flutter project. Read `docs/PROJECT_STATUS.md`, all phase documents and the current source before editing.

Important: Phase 1 is the existing foundation. Phases 2–7 are specifications, not implemented features. Implement them in order. Do not claim a phase is complete unless its source, migrations, tests and platform build are present and passing.

For each phase:
1. Inspect the existing architecture and preserve working code.
2. Propose exact files and database schema/migration changes.
3. Implement the complete feature, not mock screens or placeholder buttons.
4. Add repository/use-case validation and transactional database writes.
5. Add unit, widget and integration tests for critical workflows.
6. Run `dart format .`, `dart run build_runner build --delete-conflicting-outputs`, `flutter analyze` and `flutter test`.
7. Fix every error caused by your changes. Report any environment-only failures separately.
8. Update README and phase status honestly.
9. Do not move to the next phase until acceptance criteria pass.

Start with Phase 2 (Products, Barcode and Inventory). Add product/category/unit/barcode/warehouse/stock movement tables with proper indexes, foreign keys and migration. Implement working CRUD screens and a barcode input workflow for USB/Bluetooth HID scanners. Implement Android camera scanning behind a platform-specific adapter. Add tests for duplicate barcodes, repeated scans, stock ledger and unit conversions.

Never bypass antivirus or security protections. Do not include secrets in source or Git history. Use code signing only with a legitimately obtained certificate stored in GitHub Actions secrets.
