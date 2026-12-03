import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

class DashboardSummary {
  const DashboardSummary({
    required this.activeUsers,
    required this.loginsToday,
    required this.failedLoginsToday,
    required this.auditEventsToday,
    required this.recentActivity,
    required this.profile,
  });

  final int activeUsers;
  final int loginsToday;
  final int failedLoginsToday;
  final int auditEventsToday;
  final List<AuditLog> recentActivity;
  final BusinessProfile profile;

  /// Business details still missing, in the order they should be filled.
  List<String> get missingProfileFields => [
        if (profile.businessName.trim().isEmpty) 'business_name',
        if (profile.address.trim().isEmpty) 'address',
        if (profile.mobile.trim().isEmpty) 'mobile',
        if (profile.gstEnabled && profile.gstin.trim().isEmpty) 'gstin',
      ];

  int get profileFieldTotal => profile.gstEnabled ? 4 : 3;
}

/// Every figure comes from the local database; nothing is hard-coded.
/// Sales, stock and finance figures are added here as their tables arrive
/// in later phases.
class DashboardRepository {
  DashboardRepository(this._db, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Emits a fresh summary now and again after every database write.
  /// The update subscription is created before the first load so that no
  /// write can slip in between the two.
  Stream<DashboardSummary> watch() {
    late final StreamController<DashboardSummary> controller;
    StreamSubscription<Set<TableUpdate>>? subscription;

    Future<void> emit() async {
      try {
        final summary = await load();
        if (!controller.isClosed) controller.add(summary);
      } catch (error, stack) {
        if (!controller.isClosed) controller.addError(error, stack);
      }
    }

    controller = StreamController<DashboardSummary>(
      onListen: () {
        subscription = _db.tableUpdates().listen((_) => unawaited(emit()));
        unawaited(emit());
      },
      onCancel: () async {
        await subscription?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  Future<DashboardSummary> load() async {
    final now = _clock();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final count = countAll();

    final activeUsers = await (_db.selectOnly(_db.users)
          ..addColumns([count])
          ..where(_db.users.isActive.equals(true)))
        .map((r) => r.read(count)!)
        .getSingle();

    final loginsToday = await (_db.selectOnly(_db.loginAttempts)
          ..addColumns([count])
          ..where(
            _db.loginAttempts.success.equals(true) &
                _db.loginAttempts.attemptedAt.isBiggerOrEqualValue(startOfDay),
          ))
        .map((r) => r.read(count)!)
        .getSingle();

    final failedToday = await (_db.selectOnly(_db.loginAttempts)
          ..addColumns([count])
          ..where(
            _db.loginAttempts.success.equals(false) &
                _db.loginAttempts.attemptedAt.isBiggerOrEqualValue(startOfDay),
          ))
        .map((r) => r.read(count)!)
        .getSingle();

    final auditToday = await (_db.selectOnly(_db.auditLogs)
          ..addColumns([count])
          ..where(_db.auditLogs.createdAt.isBiggerOrEqualValue(startOfDay)))
        .map((r) => r.read(count)!)
        .getSingle();

    final recent = await (_db.select(_db.auditLogs)
          ..orderBy([
            (a) => OrderingTerm.desc(a.createdAt),
            (a) => OrderingTerm.desc(a.id),
          ])
          ..limit(10))
        .get();

    final profile = await (_db.select(_db.businessSettings)
          ..where((s) => s.id.equals(1)))
        .getSingle();

    return DashboardSummary(
      activeUsers: activeUsers,
      loginsToday: loginsToday,
      failedLoginsToday: failedToday,
      auditEventsToday: auditToday,
      recentActivity: recent,
      profile: profile,
    );
  }
}
