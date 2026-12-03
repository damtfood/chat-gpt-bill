# Phase 6 — Users, Permissions, Backup and Hardware

## Users
- Admin, Manager, Cashier and Staff roles with granular permissions.
- Permission checks enforced in repositories/use-cases as well as UI.
- Discount/refund/cancel approval thresholds.
- Cashier shift opening/closing and cash reconciliation.
- Audit log for login, edits, voids, refunds, settings and exports.

## Backup and restore
- Manual backup, scheduled local backup, selected-folder/USB backup.
- Include database and required local assets; exclude temporary files.
- Validate backup integrity and app/schema version before restore.
- Create a pre-restore backup automatically.
- Never overwrite current data without explicit confirmation.
- Restore should be atomic or recoverable after interruption.

## Hardware
- HID barcode scanners (USB/Bluetooth), Android camera scanner.
- ESC/POS receipt printers and supported Windows printer drivers.
- Barcode label printers; cash drawer kick pulse only where printer/device supports it.
- Optional weighing-scale integration behind a device adapter.

## Acceptance tests
Verify permission denial at data layer, audit trails, shift reconciliation, backup/restore on a clean machine, corrupt-backup rejection and real hardware tests on supported devices.
