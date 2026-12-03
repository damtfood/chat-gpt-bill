import 'package:flutter_test/flutter_test.dart';
import 'package:universal_billing/core/database/app_database.dart';
import 'package:universal_billing/core/database/audit_service.dart';
import 'package:universal_billing/core/security/permissions.dart';
import 'package:universal_billing/features/auth/domain/app_user.dart';
import 'package:universal_billing/features/settings/data/settings_repository.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository repo;

  const admin = AppUser(
    id: 1,
    username: 'owner',
    fullName: 'Owner',
    roleName: kRoleAdmin,
    permissions: {Perm.settingsManage, Perm.dashboardView},
  );
  const cashier = AppUser(
    id: 2,
    username: 'cash',
    fullName: 'Cash',
    roleName: kRoleCashier,
    permissions: {Perm.dashboardView, Perm.salesCreate},
  );

  setUp(() async {
    db = newMemoryDb();
    repo = SettingsRepository(db, AuditService(db));
    // The audit log references users, so create the matching rows first.
    final auth = newAuthRepo(db);
    await auth.createInitialAdmin(
      businessName: 'Seed',
      fullName: 'Owner',
      username: 'owner',
      password: 'abcdef',
    );
  });
  tearDown(() => db.close());

  test('saves changes and persists them', () async {
    final before = await repo.get();
    await repo.save(
      before.copyWith(
        businessName: 'Murugan Trader',
        mobile: '9585298480',
        invoicePrefix: 'MT',
        nextInvoiceNumber: 101,
        language: 'ta',
        themeMode: 'dark',
      ),
      actor: admin,
    );
    final after = await repo.get();
    expect(after.businessName, 'Murugan Trader');
    expect(after.mobile, '9585298480');
    expect(after.invoicePrefix, 'MT');
    expect(after.nextInvoiceNumber, 101);
    expect(after.language, 'ta');
    expect(after.themeMode, 'dark');
    expect(await db.select(db.businessSettings).get(), hasLength(1));
  });

  test('records changed fields in the audit log', () async {
    final before = await repo.get();
    await repo.save(before.copyWith(invoicePrefix: 'MT'), actor: admin);
    final log = (await db.select(db.auditLogs).get())
        .where((a) => a.action == 'settings.updated')
        .single;
    expect(log.userId, admin.id);
    expect(log.details, contains('invoicePrefix: INV -> MT'));
  });

  test('does not write an audit entry when nothing changed', () async {
    final before = await repo.get();
    await repo.save(before, actor: admin);
    final logs = (await db.select(db.auditLogs).get())
        .where((a) => a.action == 'settings.updated');
    expect(logs, isEmpty);
  });

  test('refuses users without the settings permission', () async {
    final before = await repo.get();
    expect(
      () => repo.save(before.copyWith(businessName: 'Hacked'), actor: cashier),
      throwsA(isA<PermissionDeniedException>()),
    );
    expect((await repo.get()).businessName, 'Seed');
  });

  test('watch emits the new value after a save', () async {
    final first = await repo.watch().first;
    expect(first.invoicePrefix, 'INV');
    final expectation = expectLater(
      repo.watch(),
      emitsThrough(predicate<BusinessProfile>((p) => p.invoicePrefix == 'ZZ')),
    );
    await repo.save(first.copyWith(invoicePrefix: 'ZZ'), actor: admin);
    await expectation;
  });
}
