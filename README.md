# Universal Billing — Offline POS & Inventory

Flutter application source for an offline-first billing system. Windows is the primary release target; Android is supported for mobile use and camera barcode scanning. A web build is retained as an experimental target and needs Drift WASM runtime assets.

## Premium interface

The UI uses a premium evergreen/emerald design system with grouped navigation, responsive dashboard cards, quick actions, refined form controls, branded authentication screens and light/dark themes. See `docs/PREMIUM_UI_DESIGN.md` for the visual QA checklist.

## Implemented source modules

- First-run owner setup, local password login, role/permission foundation, login lockout, audit records and business settings.
- Product catalogue with SKU/code, primary barcode, price, cost, GST rate, unit, stock and reorder level; create, edit and delete controls.
- USB/Bluetooth HID barcode input on desktop; Android camera scanning through `mobile_scanner`; repeat scans increase cart quantity.
- POS checkout with customer lookup/create, cash/UPI/card/bank payment selection, partial payment and outstanding due.
- Transactional sales repository: invoice, invoice lines, payment allocations, stock movements and basic double-entry ledger postings are committed together.
- Sales history, invoice detail view and 80mm print layout through the operating system print dialog.
- Purchase receiving for one product line per entry; stock and supplier payable ledger are updated. Purchase returns and supplier payment entries are also recorded.
- Sales returns and purchase returns with original transaction/product validation, return-quantity caps, stock movement and ledger entries.
- Inventory stock adjustment with reason and stock movement history.
- Customer and supplier master records; expense entry and ledger postings.
- Customer due collection and supplier payment screens; collection status and ledger postings update when payment is received.
- Basic sales, GST, expenses, low-stock and payment reports.
- Local timestamped SQLite backup copy for Windows/Android.
- GitHub Actions workflows for Windows installer and Android APK; Inno Setup installer, SHA-256 checksums and optional Authenticode signing.

## Important limits — verify before real commercial use

This is a developed source baseline, not a certified production release. The authoring runtime did not contain Flutter/Dart, so the project has **not** been compiled, analysed or tested here. Run the GitHub workflows and fix any SDK/package/compiler issues before using it with live business data.

Not yet complete: full multi-line purchase editor; fully reconciled customer/supplier party ledgers and settlement allocation; complete accounting statements (trial balance, P&L and balance sheet with reviewed chart of accounts); full GST statutory reconciliation/export validation; multi-warehouse transfers; label printing and cash-drawer/customer-display hardware; invoice cancellation/reversal approval flow; editable custom role permissions; CSV/XLSX export; multi-branch; and signed installer distribution. The 80mm print layout uses the OS print dialog and must be tested with the exact printer/driver. Android camera permission is added by the Android GitHub workflow.

No software can guarantee that Microsoft Defender or Chrome will never warn. Unsigned builds may show SmartScreen warnings. Use a legitimate code-signing certificate, sign both app and installer, timestamp signatures and submit false positives to the relevant vendor. Do not disable antivirus or browser protections.

## Build on Windows

Prerequisites: Flutter stable (Dart 3.5+), Windows 10/11, Visual Studio 2022 with **Desktop development with C++**, Git, and Inno Setup 6 for the installer.

```powershell
flutter config --enable-windows-desktop
flutter create --platforms=windows,android,web --project-name universal_billing .
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter build windows --release
```

Run `BUILD_WINDOWS_EXE.bat` for the local build flow. Push to GitHub and run **Actions → Build Windows Installer** to get the setup EXE artifact. The Android workflow creates an APK artifact. Web requires `sqlite3.wasm` and `drift_worker.js` in `web/` as documented at https://drift.simonbinder.eu/platforms/web/.

## Data storage

Native builds use SQLite under the OS application-support directory: `universal_billing/billing.sqlite`. Use the in-app Backup screen to create a timestamped copy. Keep backups on a separate USB drive. The Restore button validates required tables, replaces the database contents transactionally and checks foreign keys. Use a backup created by the same application version; keep a second copy outside the PC.

## Scanner behaviour

Desktop scanners must operate in USB/Bluetooth HID keyboard mode and send Enter after the barcode. Android uses the device camera. Barcode lookup supports the product's primary barcode, SKU/code and the alternate `product_barcodes` table (alternate barcode assignment UI remains to be added).
