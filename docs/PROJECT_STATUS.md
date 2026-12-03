# Phase 1–7 integrated source status

The project contains working source implementations for the workflows listed below. It has not been compiled in this authoring runtime because Flutter/Dart are not installed here. A green GitHub Actions run and manual device testing are required before calling the build release-ready.

| Phase | Included source | Remaining before production |
|---|---|---|
| 1 Foundation | Setup/login, PBKDF2 password hashing, role/permission foundation, settings, navigation, dashboard and audit tables | Compile/test; full user permission editor; stronger migration tests |
| 2 Product/barcode/inventory | Product CRUD, SKU and barcode lookup, desktop HID scan, Android camera scan, stock movement, purchase receiving and stock adjustment | Alternate barcode assignment UI, label printing, warehouses/transfers, batch/expiry/serial tracking |
| 3 POS/sales/GST/printing | Cart, repeat scans, invoice numbering, GST calculation, cash/UPI/card/bank, partial/due, invoice history, 80mm print dialog | Full GST inclusive/exclusive configuration, bill discounts, tax invoice statutory review, print-driver QA, cancel/reversal flow |
| 4 Purchase/returns | Customer/supplier CRUD, single-line purchase receiving, sales/purchase returns, supplier payment entries and stock restoration | Multi-line purchase UI, party-wise payment allocation and customer/supplier statements, refund approval and reconciliation |
| 5 Accounts/reports | Sales/collection/purchase/expense/return ledger postings and basic dashboard summaries | Reviewed chart of accounts, trial balance, complete P&L/balance sheet, bank reconciliation, XLSX/CSV exports, date-filtered GST reports |
| 6 Users/backup/hardware | Local roles, staff creation/activation, login/audit records, timestamped local database backup | Edit/reset password, role permission editor, cash drawer/customer display, hardware QA |
| 7 Release QA | Windows workflow + installer + optional signing + checksums; Android APK workflow | Must run CI; sign with trusted certificate; Windows/Android acceptance, backup/restore test, scanner/print test, security review |

## Safety and distribution

Do not disable Defender, SmartScreen or Chrome protections. Unsigned downloads can be warned about. Code signing reduces publisher warnings but does not guarantee no warning or block. Submit false positives to Microsoft/Google when necessary.
