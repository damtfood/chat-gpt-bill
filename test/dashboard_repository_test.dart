import 'package:flutter_test/flutter_test.dart';
import 'package:universal_billing/core/database/app_database.dart';
import 'package:universal_billing/features/auth/data/auth_repository.dart';
import 'package:universal_billing/features/dashboard/data/dashboard_repository.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late AuthRepository auth;
  late DashboardRepository dashboard;
  final now = DateTime.now();

  setUp(() {
    db = newMemoryDb();
    auth = newAuthRepo(db);
    dashboard = DashboardRepository(db, clock: () => now);
  });
  tearDown(() => db.close());

  test('reports zero activity on a fresh database', () async {
    final s = await dashboard.load();
    expect(s.activeUsers, 0);
    expect(s.loginsToday, 0);
    expect(s.failedLoginsToday, 0);
    expect(s.recentActivity, isEmpty);
    expect(s.missingProfileFields, contains('business_name'));
  });

  test('figures come from recorded database rows', () async {
    await auth.createInitialAdmin(
      businessName: 'Murugan Trader',
      fullName: 'Owner',
      username: 'owner',
      password: 'abcdef',
    );
    await auth.login('owner', 'abcdef');
    await expectAuthFailure(
      auth.login('owner', 'nope'),
      AuthFailure.invalidCredentials,
    );

    final s = await dashboard.load();
    expect(s.activeUsers, 1);
    expect(s.loginsToday, 1);
    expect(s.failedLoginsToday, 1);
    expect(s.auditEventsToday, 2); // setup.completed + auth.login
    expect(
      s.recentActivity.map((a) => a.action),
      containsAll(['setup.completed', 'auth.login']),
    );
    expect(s.profile.businessName, 'Murugan Trader');
    expect(s.missingProfileFields, ['address', 'mobile', 'gstin']);
    expect(s.profileFieldTotal, 4);
  });

  test('watch re-emits when data changes', () async {
    final stream = dashboard.watch();
    final expectation = expectLater(
      stream,
      emitsThrough(predicate<DashboardSummary>((s) => s.activeUsers == 1)),
    );
    await auth.createInitialAdmin(
      businessName: 'B',
      fullName: 'N',
      username: 'owner',
      password: 'abcdef',
    );
    await expectation;
  });
}
