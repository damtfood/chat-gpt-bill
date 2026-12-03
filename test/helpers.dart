import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:universal_billing/core/database/app_database.dart';
import 'package:universal_billing/core/database/audit_service.dart';
import 'package:universal_billing/core/security/password_hasher.dart';
import 'package:universal_billing/features/auth/data/auth_repository.dart';

AppDatabase newMemoryDb() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory());
}

/// Fast hasher so tests do not spend time on key stretching.
PasswordHasher testHasher() => PasswordHasher(iterations: 200);

AuthRepository newAuthRepo(AppDatabase db, {DateTime Function()? clock}) =>
    AuthRepository(db, testHasher(), AuditService(db), clock: clock);

Future<void> expectAuthFailure(
  Future<Object?> future,
  AuthFailure failure,
) async {
  try {
    await future;
  } on AuthException catch (e) {
    if (e.failure != failure) {
      throw StateError('Expected $failure but got ${e.failure}');
    }
    return;
  }
  throw StateError('Expected AuthException($failure) but none was thrown');
}
