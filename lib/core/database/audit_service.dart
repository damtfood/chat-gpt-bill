import 'package:drift/drift.dart';

import 'app_database.dart';

/// Writes tamper-evident history of important actions.
class AuditService {
  AuditService(this._db);

  final AppDatabase _db;

  Future<void> log(
    String action, {
    int? userId,
    String? username,
    String? entity,
    String? entityId,
    String? details,
  }) async {
    await _db.into(_db.auditLogs).insert(
          AuditLogsCompanion.insert(
            action: action,
            userId: Value(userId),
            username: Value(username),
            entity: Value(entity),
            entityId: Value(entityId),
            details: Value(details),
          ),
        );
  }
}
