import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/audit_service.dart';
import '../../../core/security/password_hasher.dart';
import '../../../core/security/permissions.dart';
import '../domain/app_user.dart';

enum AuthFailure {
  invalidInput,
  weakPassword,
  invalidCredentials,
  accountLocked,
  accountInactive,
  setupAlreadyDone,
}

class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;

  @override
  String toString() => 'AuthException($failure)';
}

class AuthRepository {
  AuthRepository(
    this._db,
    this._hasher,
    this._audit, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const int maxFailedAttempts = 5;
  static const Duration lockoutWindow = Duration(minutes: 10);
  static const int minPasswordLength = 6;
  static final RegExp _usernameRule = RegExp(r'^[a-z0-9._-]{3,40}$');

  final AppDatabase _db;
  final PasswordHasher _hasher;
  final AuditService _audit;
  final DateTime Function() _clock;

  static String normalizeUsername(String value) => value.trim().toLowerCase();

  static bool isValidUsername(String value) =>
      _usernameRule.hasMatch(normalizeUsername(value));

  Future<bool> hasUsers() async {
    final count = countAll();
    final query = _db.selectOnly(_db.users)..addColumns([count]);
    final total = await query.map((row) => row.read(count)!).getSingle();
    return total > 0;
  }

  /// First-run setup: creates the owner's Admin account and stores the
  /// business name. Only allowed while no user exists.
  Future<AppUser> createInitialAdmin({
    required String businessName,
    required String fullName,
    required String username,
    required String password,
  }) async {
    final uname = normalizeUsername(username);
    if (businessName.trim().isEmpty ||
        fullName.trim().isEmpty ||
        !isValidUsername(uname)) {
      throw const AuthException(AuthFailure.invalidInput);
    }
    if (password.length < minPasswordLength) {
      throw const AuthException(AuthFailure.weakPassword);
    }
    final hash = _hasher.hash(password);

    final userId = await _db.transaction(() async {
      if (await hasUsers()) {
        throw const AuthException(AuthFailure.setupAlreadyDone);
      }
      final role = await (_db.select(_db.roles)
            ..where((r) => r.name.equals(kRoleAdmin)))
          .getSingle();
      final id = await _db.into(_db.users).insert(
            UsersCompanion.insert(
              username: uname,
              fullName: fullName.trim(),
              passwordHash: hash,
              roleId: role.id,
            ),
          );
      await (_db.update(_db.businessSettings)..where((s) => s.id.equals(1)))
          .write(
        BusinessSettingsCompanion(
          businessName: Value(businessName.trim()),
          updatedAt: Value(_clock()),
        ),
      );
      await _audit.log(
        'setup.completed',
        userId: id,
        username: uname,
        entity: 'user',
        entityId: '$id',
      );
      return id;
    });
    return _loadUser(userId);
  }

  Future<AppUser> login(String username, String password) async {
    final uname = normalizeUsername(username);
    if (uname.isEmpty || password.isEmpty) {
      throw const AuthException(AuthFailure.invalidCredentials);
    }
    final now = _clock();
    if (await _recentFailures(uname, now) >= maxFailedAttempts) {
      throw const AuthException(AuthFailure.accountLocked);
    }

    final user = await (_db.select(_db.users)
          ..where((u) => u.username.equals(uname)))
        .getSingleOrNull();
    final passwordOk = user != null && _hasher.verify(password, user.passwordHash);
    if (user == null || !passwordOk) {
      await _recordAttempt(uname, success: false, userId: user?.id, at: now);
      throw const AuthException(AuthFailure.invalidCredentials);
    }
    if (!user.isActive) {
      await _recordAttempt(uname, success: false, userId: user.id, at: now);
      throw const AuthException(AuthFailure.accountInactive);
    }

    await _db.transaction(() async {
      await (_db.update(_db.users)..where((u) => u.id.equals(user.id)))
          .write(UsersCompanion(lastLoginAt: Value(now)));
      await _recordAttempt(uname, success: true, userId: user.id, at: now);
      await _audit.log(
        'auth.login',
        userId: user.id,
        username: uname,
        entity: 'user',
        entityId: '${user.id}',
      );
    });
    return _loadUser(user.id);
  }

  Future<void> recordLogout(AppUser user) => _audit.log(
        'auth.logout',
        userId: user.id,
        username: user.username,
        entity: 'user',
        entityId: '${user.id}',
      );

  Future<void> _recordAttempt(
    String username, {
    required bool success,
    required int? userId,
    required DateTime at,
  }) async {
    await _db.into(_db.loginAttempts).insert(
          LoginAttemptsCompanion.insert(
            username: username,
            success: success,
            userId: Value(userId),
            attemptedAt: Value(at),
          ),
        );
  }

  /// Failed attempts inside the lockout window, counted from the last
  /// successful sign-in if there was one.
  Future<int> _recentFailures(String username, DateTime now) async {
    var since = now.subtract(lockoutWindow);
    final attempts = _db.loginAttempts;
    final lastSuccess = await (_db.select(attempts)
          ..where(
            (a) =>
                a.username.equals(username) &
                a.success.equals(true) &
                a.attemptedAt.isBiggerThanValue(since),
          )
          ..orderBy([(a) => OrderingTerm.desc(a.attemptedAt)])
          ..limit(1))
        .getSingleOrNull();
    if (lastSuccess != null) since = lastSuccess.attemptedAt;

    final count = countAll();
    final query = _db.selectOnly(attempts)
      ..addColumns([count])
      ..where(
        attempts.username.equals(username) &
            attempts.success.equals(false) &
            attempts.attemptedAt.isBiggerThanValue(since),
      );
    return query.map((row) => row.read(count)!).getSingle();
  }

  Future<AppUser> _loadUser(int id) async {
    final user = await (_db.select(_db.users)..where((u) => u.id.equals(id)))
        .getSingle();
    final role = await (_db.select(_db.roles)
          ..where((r) => r.id.equals(user.roleId)))
        .getSingle();
    final query = _db.select(_db.rolePermissions).join([
      innerJoin(
        _db.permissions,
        _db.permissions.id.equalsExp(_db.rolePermissions.permissionId),
      ),
    ])
      ..where(_db.rolePermissions.roleId.equals(role.id));
    final rows = await query.get();
    return AppUser(
      id: user.id,
      username: user.username,
      fullName: user.fullName,
      roleName: role.name,
      permissions: {for (final r in rows) r.readTable(_db.permissions).code},
    );
  }
}
