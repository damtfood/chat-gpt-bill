import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../security/password_hasher.dart';
import 'app_database.dart';
import 'audit_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});

final passwordHasherProvider = Provider<PasswordHasher>((ref) => PasswordHasher());

final auditServiceProvider = Provider<AuditService>(
  (ref) => AuditService(ref.watch(appDatabaseProvider)),
);
