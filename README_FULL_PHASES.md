# Universal Billing — Phase 1–7 integrated source

This project integrates the offline Flutter/SQLite foundation and the current business workflows in one codebase.

| Phase | Current implementation |
|---|---|
| 1 Foundation | Local setup/login, PBKDF2 password hashes, roles/permissions foundation, business settings, responsive navigation, dashboard and audit tables |
| 2 Products & inventory | Product CRUD, barcode/SKU fields, desktop HID scanning, Android camera scanning, stock movements, purchase stock receipt and manual stock adjustment |
| 3 POS & GST | POS cart, repeat scan quantity, GST calculations, invoice numbering, partial payment/due, sales history, invoice detail and 80mm print layout |
| 4 Purchase & returns | Purchase receipt for one product line, supplier/customer master data, sales and purchase returns, supplier payments and stock restoration |
| 5 Accounts & reports | Transaction ledger postings for sales, collections, purchases, expenses and returns; basic payment/sales/GST/expense/stock summaries |
| 6 Users & backup | Local role framework, staff creation/activation, audit/login records and timestamped local SQLite backup |
| 7 Release | Windows GitHub Actions build + Inno Setup, optional Authenticode signing, SHA-256; Android APK workflow |

## Release gate

Flutter SDK was unavailable in the authoring environment. The source ZIP is therefore not represented as compiled or tested. The GitHub Actions runs are the required next verification gate. Do not use this with live financial records until `flutter analyze`, `flutter test`, Windows release build, Android build and hands-on acceptance tests all pass.

See `docs/PROJECT_STATUS.md` for remaining production tasks and `SECURITY_AND_SMARTSCREEN.md` for code signing guidance.
