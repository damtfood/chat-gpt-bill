import 'package:drift/drift.dart';

import '../security/permissions.dart';
import 'connection/connection.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Roles,
    Permissions,
    RolePermissions,
    Users,
    BusinessSettings,
    AuditLogs,
    LoginAttempts,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Opens the persistent, platform-appropriate database
  /// (SQLite file on Windows/Android, IndexedDB/OPFS on web).
  AppDatabase.open() : super(openConnection());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedRolesAndPermissions();
          await _createBusinessTables(m);
          await _createAdvancedTables();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) await _createBusinessTables(m);
          if (from < 4) await _createAdvancedTables();
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await into(businessSettings).insert(
            const BusinessSettingsCompanion(id: Value(1)),
            mode: InsertMode.insertOrIgnore,
          );
        },
      );

  Future<void> _createBusinessTables(Migrator m) async {
    const statements = <String>[
      "CREATE TABLE products (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, code TEXT UNIQUE, barcode TEXT UNIQUE, category TEXT, unit TEXT NOT NULL DEFAULT 'PCS', price REAL NOT NULL DEFAULT 0, cost REAL NOT NULL DEFAULT 0, gst_rate REAL NOT NULL DEFAULT 0, stock REAL NOT NULL DEFAULT 0, min_stock REAL NOT NULL DEFAULT 0, active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE customers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, mobile TEXT, address TEXT, gstin TEXT, opening_balance REAL NOT NULL DEFAULT 0, credit_limit REAL NOT NULL DEFAULT 0)",
      "CREATE TABLE suppliers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, mobile TEXT, address TEXT, gstin TEXT, opening_balance REAL NOT NULL DEFAULT 0)",
      "CREATE TABLE invoices (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_no TEXT NOT NULL UNIQUE, customer_id INTEGER, subtotal REAL NOT NULL, discount REAL NOT NULL DEFAULT 0, tax REAL NOT NULL DEFAULT 0, total REAL NOT NULL, payment_method TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'PAID', created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE invoice_items (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_id INTEGER NOT NULL REFERENCES invoices(id), product_id INTEGER NOT NULL REFERENCES products(id), product_name TEXT NOT NULL, qty REAL NOT NULL, unit_price REAL NOT NULL, cost_price REAL NOT NULL DEFAULT 0, tax_rate REAL NOT NULL DEFAULT 0, line_total REAL NOT NULL)",
      "CREATE TABLE payments (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_id INTEGER REFERENCES invoices(id), method TEXT NOT NULL, amount REAL NOT NULL, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE purchases (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_name TEXT NOT NULL, invoice_no TEXT, total REAL NOT NULL, status TEXT NOT NULL DEFAULT 'DRAFT', created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, supplier_id INTEGER REFERENCES suppliers(id))",
      "CREATE TABLE purchase_items (id INTEGER PRIMARY KEY AUTOINCREMENT, purchase_id INTEGER NOT NULL REFERENCES purchases(id), product_id INTEGER REFERENCES products(id), product_name TEXT NOT NULL, qty REAL NOT NULL, unit_cost REAL NOT NULL, line_total REAL NOT NULL)",
      "CREATE TABLE expenses (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount REAL NOT NULL, note TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE stock_movements (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER NOT NULL REFERENCES products(id), movement_type TEXT NOT NULL, quantity REAL NOT NULL, reference TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE cash_transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, category TEXT, amount REAL NOT NULL, note TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE INDEX idx_products_barcode ON products(barcode)",
      "CREATE INDEX idx_invoices_date ON invoices(created_at)",
      "CREATE INDEX idx_stock_product ON stock_movements(product_id, created_at)",
    ];
    for (final sql in statements) { await customStatement(sql); }
  }

  Future<void> _createAdvancedTables() async {
    const statements = <String>[
      "CREATE TABLE IF NOT EXISTS product_barcodes (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE, barcode TEXT NOT NULL UNIQUE, label TEXT)",
      "CREATE TABLE IF NOT EXISTS warehouses (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE, address TEXT, active INTEGER NOT NULL DEFAULT 1)",
      "CREATE TABLE IF NOT EXISTS stock_adjustments (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER NOT NULL REFERENCES products(id), quantity_before REAL NOT NULL, quantity_change REAL NOT NULL, quantity_after REAL NOT NULL, reason TEXT NOT NULL, reference TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE IF NOT EXISTS invoice_returns (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_id INTEGER NOT NULL REFERENCES invoices(id), return_no TEXT NOT NULL UNIQUE, amount REAL NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE IF NOT EXISTS invoice_return_items (id INTEGER PRIMARY KEY AUTOINCREMENT, return_id INTEGER NOT NULL REFERENCES invoice_returns(id), product_id INTEGER NOT NULL REFERENCES products(id), qty REAL NOT NULL, amount REAL NOT NULL)",
      "CREATE TABLE IF NOT EXISTS purchase_returns (id INTEGER PRIMARY KEY AUTOINCREMENT, purchase_id INTEGER NOT NULL REFERENCES purchases(id), return_no TEXT NOT NULL UNIQUE, amount REAL NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE IF NOT EXISTS purchase_return_items (id INTEGER PRIMARY KEY AUTOINCREMENT, return_id INTEGER NOT NULL REFERENCES purchase_returns(id), product_id INTEGER NOT NULL REFERENCES products(id), qty REAL NOT NULL, amount REAL NOT NULL)",
      "CREATE TABLE IF NOT EXISTS supplier_payments (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER REFERENCES suppliers(id), purchase_id INTEGER REFERENCES purchases(id), method TEXT NOT NULL, amount REAL NOT NULL, note TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE IF NOT EXISTS ledger_entries (id INTEGER PRIMARY KEY AUTOINCREMENT, entry_date TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, account_name TEXT NOT NULL, debit REAL NOT NULL DEFAULT 0, credit REAL NOT NULL DEFAULT 0, reference_type TEXT, reference_id INTEGER, narration TEXT)",
      "CREATE TABLE IF NOT EXISTS payment_allocations (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_id INTEGER NOT NULL REFERENCES invoices(id), method TEXT NOT NULL, amount REAL NOT NULL, reference TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)",
      "CREATE TABLE IF NOT EXISTS app_preferences (pref_key TEXT PRIMARY KEY, pref_value TEXT NOT NULL)",
      "CREATE INDEX IF NOT EXISTS idx_product_barcodes_product ON product_barcodes(product_id)",
      "CREATE INDEX IF NOT EXISTS idx_ledger_date ON ledger_entries(entry_date)",
      "CREATE INDEX IF NOT EXISTS idx_returns_invoice ON invoice_returns(invoice_id)",
    ];
    for (final sql in statements) { await customStatement(sql); }
    try { await customStatement('ALTER TABLE invoice_items ADD COLUMN cost_price REAL NOT NULL DEFAULT 0'); } catch (_) { /* already present in a fresh database */ }
    try { await customStatement('ALTER TABLE purchases ADD COLUMN supplier_id INTEGER REFERENCES suppliers(id)'); } catch (_) { /* already present in a fresh database */ }
  }

  Future<void> _seedRolesAndPermissions() async {
    await batch((b) {
      b.insertAll(permissions, [
        for (final p in kPermissionCatalog)
          PermissionsCompanion.insert(
            code: p.code,
            label: p.label,
            module: p.module,
          ),
      ]);
    });
    final idByCode = {
      for (final p in await select(permissions).get()) p.code: p.id,
    };
    for (final role in kSystemRoles) {
      final roleId = await into(roles).insert(
        RolesCompanion.insert(
          name: role.name,
          description: Value(role.description),
        ),
      );
      await batch((b) {
        b.insertAll(rolePermissions, [
          for (final code in role.permissions)
            RolePermissionsCompanion.insert(
              roleId: roleId,
              permissionId: idByCode[code]!,
            ),
        ]);
      });
    }
  }
}
