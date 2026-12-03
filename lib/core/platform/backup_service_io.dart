import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../database/app_database.dart';

Future<String> createLocalBackup(AppDatabase db) async {
  await db.customStatement('PRAGMA wal_checkpoint(FULL)');
  final root = await getApplicationSupportDirectory();
  final folder = Directory(p.join(root.path, 'universal_billing'));
  await folder.create(recursive: true);
  final source = File(p.join(folder.path, 'billing.sqlite'));
  if (!await source.exists()) throw StateError('Database file was not found.');
  final backupDir = Directory(p.join(root.path, 'UniversalBillingBackups'));
  await backupDir.create(recursive: true);
  final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
  final target = File(p.join(backupDir.path, 'billing-$stamp.sqlite'));
  await source.copy(target.path);
  return target.path;
}

Future<String?> restoreLocalBackup(AppDatabase db) async {
  final selection = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['sqlite', 'db'],
    allowMultiple: false,
    withData: false,
  );
  if (selection == null || selection.files.isEmpty) return null;
  final path = selection.files.single.path;
  if (path == null || !await File(path).exists()) {
    throw StateError('Selected backup file cannot be accessed.');
  }
  final root = await getApplicationSupportDirectory();
  final activePath = p.normalize(p.join(root.path, 'universal_billing', 'billing.sqlite'));
  if (p.normalize(path) == activePath) throw ArgumentError('Choose a backup file, not the live database.');
  final escaped = path.replaceAll("'", "''");
  await db.customStatement('PRAGMA wal_checkpoint(FULL)');
  await db.customStatement("ATTACH DATABASE '$escaped' AS restore_source");
  var attached = true;
  try {
    final required = <String>[
      'roles','permissions','role_permissions','users','business_settings',
      'audit_logs','login_attempts','products','customers','suppliers',
      'invoices','invoice_items','payments','purchases','purchase_items',
      'expenses','stock_movements','cash_transactions','product_barcodes',
      'warehouses','stock_adjustments','invoice_returns','invoice_return_items','purchase_returns','purchase_return_items',
      'supplier_payments','ledger_entries','payment_allocations','app_preferences',
    ];
    final availableRows = await db.customSelect(
      "SELECT name FROM restore_source.sqlite_master WHERE type='table'",
    ).get();
    final available = availableRows.map((r) => r.data['name'] as String).toSet();
    final missing = required.where((name) => !available.contains(name)).toList();
    if (missing.isNotEmpty) {
      throw StateError('Backup is incomplete or from an incompatible version. Missing: ${missing.join(', ')}');
    }
    await db.customStatement('PRAGMA foreign_keys = OFF');
    await db.transaction(() async {
      const deleteOrder = [
        'purchase_return_items','purchase_returns','invoice_return_items','invoice_returns','payment_allocations','payments',
        'invoice_items','invoices','purchase_items','purchases','stock_adjustments',
        'stock_movements','product_barcodes','products','customers','suppliers',
        'expenses','cash_transactions','supplier_payments','ledger_entries',
        'warehouses','app_preferences','login_attempts','audit_logs','users',
        'role_permissions','permissions','roles','business_settings',
      ];
      const insertOrder = [
        'roles','permissions','role_permissions','users','business_settings',
        'audit_logs','login_attempts','products','product_barcodes','warehouses',
        'customers','suppliers','invoices','invoice_items','payments',
        'payment_allocations','purchases','purchase_items','purchase_returns','purchase_return_items','expenses',
        'stock_movements','cash_transactions','stock_adjustments','invoice_returns',
        'supplier_payments','ledger_entries','app_preferences',
      ];
      for (final table in deleteOrder) {
        await db.customStatement('DELETE FROM main.$table');
      }
      for (final table in insertOrder) {
        await db.customStatement('INSERT INTO main.$table SELECT * FROM restore_source.$table');
      }
    });
    await db.customStatement('PRAGMA foreign_keys = ON');
    final violations = await db.customSelect('PRAGMA foreign_key_check').get();
    if (violations.isNotEmpty) throw StateError('Backup restore failed foreign-key validation.');
    await db.customStatement('DETACH DATABASE restore_source');
    attached = false;
    return path;
  } finally {
    try { await db.customStatement('PRAGMA foreign_keys = ON'); } catch (_) {}
    if (attached) {
      try { await db.customStatement('DETACH DATABASE restore_source'); } catch (_) {}
    }
  }
}
