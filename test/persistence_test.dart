import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:universal_billing/core/database/app_database.dart';
import 'package:universal_billing/core/database/audit_service.dart';
import 'package:universal_billing/features/auth/data/auth_repository.dart';
import 'package:universal_billing/features/settings/data/settings_repository.dart';

import 'helpers.dart';

/// Simulates closing and reopening the application on a real SQLite file.
void main() {
  late Directory dir;
  late File file;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    dir = Directory.systemTemp.createTempSync('billing_persist_');
    file = File(p.join(dir.path, 'billing.sqlite'));
  });
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('accounts and settings survive an application restart', () async {
    // --- first run ---
    final first = AppDatabase(NativeDatabase(file));
    final auth1 = newAuthRepo(first);
    final owner = await auth1.createInitialAdmin(
      businessName: 'Murugan Trader',
      fullName: 'Owner One',
      username: 'owner',
      password: 'correct-horse',
    );
    final settings1 = SettingsRepository(first, AuditService(first));
    final current = await settings1.get();
    await settings1.save(
      current.copyWith(invoicePrefix: 'MT', nextInvoiceNumber: 42),
      actor: owner,
    );
    await first.close();
    expect(file.existsSync(), isTrue);

    // --- second run, fresh connection to the same file ---
    final second = AppDatabase(NativeDatabase(file));
    addTearDown(second.close);
    final auth2 = newAuthRepo(second);

    expect(await auth2.hasUsers(), isTrue);
    final again = await auth2.login('owner', 'correct-horse');
    expect(again.fullName, 'Owner One');

    final saved = await SettingsRepository(second, AuditService(second)).get();
    expect(saved.businessName, 'Murugan Trader');
    expect(saved.invoicePrefix, 'MT');
    expect(saved.nextInvoiceNumber, 42);

    // Reopening must not re-seed or duplicate reference data.
    expect(await second.select(second.roles).get(), hasLength(4));
    expect(await second.select(second.businessSettings).get(), hasLength(1));
    final audit = await second.select(second.auditLogs).get();
    expect(
      audit.map((a) => a.action),
      containsAll(['setup.completed', 'settings.updated', 'auth.login']),
    );
  });
}
