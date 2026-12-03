import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_billing/core/database/app_database.dart';
import 'package:universal_billing/core/security/permissions.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newMemoryDb());
  tearDown(() => db.close());

  test('seeds the four system roles', () async {
    final names = (await db.select(db.roles).get()).map((r) => r.name);
    expect(
      names,
      unorderedEquals([kRoleAdmin, kRoleManager, kRoleCashier, kRoleStaff]),
    );
  });

  test('admin role holds every permission, cashier only a few', () async {
    final all = await db.select(db.permissions).get();
    expect(all.length, kPermissionCatalog.length);

    Future<int> countFor(String roleName) async {
      final role = await (db.select(db.roles)
            ..where((r) => r.name.equals(roleName)))
          .getSingle();
      final rows = await (db.select(db.rolePermissions)
            ..where((rp) => rp.roleId.equals(role.id)))
          .get();
      return rows.length;
    }

    expect(await countFor(kRoleAdmin), kPermissionCatalog.length);
    expect(await countFor(kRoleManager), kPermissionCatalog.length - 1);
    expect(await countFor(kRoleCashier), 3);
  });

  test('creates the single business settings row with defaults', () async {
    final rows = await db.select(db.businessSettings).get();
    expect(rows, hasLength(1));
    final s = rows.single;
    expect(s.id, 1);
    expect(s.currencyCode, 'INR');
    expect(s.invoicePrefix, 'INV');
    expect(s.nextInvoiceNumber, 1);
    expect(s.negativeStockAllowed, isFalse);
    expect(s.language, 'en');
  });

  test('enforces foreign keys', () async {
    await db.select(db.roles).get(); // open the database
    expect(
      () => db.into(db.users).insert(
            UsersCompanion.insert(
              username: 'ghost',
              fullName: 'Ghost',
              passwordHash: 'x',
              roleId: 9999,
            ),
          ),
      throwsA(isA<Exception>()),
    );
  });

  test('usernames are unique', () async {
    final role = await (db.select(db.roles)
          ..where((r) => r.name.equals(kRoleAdmin)))
        .getSingle();
    UsersCompanion user() => UsersCompanion.insert(
          username: 'owner',
          fullName: 'Owner',
          passwordHash: 'x',
          roleId: role.id,
        );
    await db.into(db.users).insert(user());
    expect(() => db.into(db.users).insert(user()), throwsA(isA<Exception>()));
  });
}
