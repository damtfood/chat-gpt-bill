import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_billing/core/database/app_database.dart';
import 'package:universal_billing/core/security/permissions.dart';
import 'package:universal_billing/features/auth/data/auth_repository.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late AuthRepository repo;

  setUp(() {
    db = newMemoryDb();
    now = DateTime(2026, 12, 3, 10, 0);
    repo = newAuthRepo(db, clock: () => now);
  });
  tearDown(() => db.close());

  Future<void> setUpOwner() => repo.createInitialAdmin(
        businessName: 'Murugan Trader',
        fullName: 'Owner One',
        username: 'Owner',
        password: 'correct-horse',
      );

  group('first-run setup', () {
    test('creates an admin with all permissions and stores the business name',
        () async {
      expect(await repo.hasUsers(), isFalse);
      final user = await repo.createInitialAdmin(
        businessName: '  Murugan Trader ',
        fullName: 'Owner One',
        username: 'OWNER',
        password: 'correct-horse',
      );
      expect(await repo.hasUsers(), isTrue);
      expect(user.username, 'owner');
      expect(user.roleName, kRoleAdmin);
      expect(user.permissions.length, kPermissionCatalog.length);
      expect(user.can(Perm.settingsManage), isTrue);

      final settings = await db.select(db.businessSettings).getSingle();
      expect(settings.businessName, 'Murugan Trader');

      final audit = await db.select(db.auditLogs).get();
      expect(audit.map((a) => a.action), contains('setup.completed'));
    });

    test('stores a hash, not the password', () async {
      await setUpOwner();
      final row = await db.select(db.users).getSingle();
      expect(row.passwordHash, isNot(contains('correct-horse')));
      expect(row.passwordHash, startsWith('pbkdf2-sha256'));
    });

    test('can only run once', () async {
      await setUpOwner();
      await expectAuthFailure(
        repo.createInitialAdmin(
          businessName: 'Other',
          fullName: 'Someone',
          username: 'second',
          password: 'another-pass',
        ),
        AuthFailure.setupAlreadyDone,
      );
      expect((await db.select(db.users).get()), hasLength(1));
    });

    test('rejects weak passwords and bad usernames', () async {
      await expectAuthFailure(
        repo.createInitialAdmin(
          businessName: 'B',
          fullName: 'N',
          username: 'owner',
          password: '12345',
        ),
        AuthFailure.weakPassword,
      );
      await expectAuthFailure(
        repo.createInitialAdmin(
          businessName: 'B',
          fullName: 'N',
          username: 'a b',
          password: '123456',
        ),
        AuthFailure.invalidInput,
      );
      await expectAuthFailure(
        repo.createInitialAdmin(
          businessName: ' ',
          fullName: 'N',
          username: 'owner',
          password: '123456',
        ),
        AuthFailure.invalidInput,
      );
      expect(await repo.hasUsers(), isFalse);
    });
  });

  group('login', () {
    setUp(() => setUpOwner());

    test('accepts correct credentials (case-insensitive username)', () async {
      now = DateTime(2026, 12, 3, 11, 0);
      final user = await repo.login(' OWNER ', 'correct-horse');
      expect(user.username, 'owner');

      final row = await db.select(db.users).getSingle();
      expect(row.lastLoginAt, now);

      final attempts = await db.select(db.loginAttempts).get();
      expect(attempts.single.success, isTrue);
      final audit = await db.select(db.auditLogs).get();
      expect(audit.map((a) => a.action), contains('auth.login'));
    });

    test('rejects a wrong password and records the failure', () async {
      await expectAuthFailure(
        repo.login('owner', 'wrong-pass'),
        AuthFailure.invalidCredentials,
      );
      final attempts = await db.select(db.loginAttempts).get();
      expect(attempts.single.success, isFalse);
    });

    test('rejects an unknown user the same way', () async {
      await expectAuthFailure(
        repo.login('nobody', 'whatever'),
        AuthFailure.invalidCredentials,
      );
    });

    test('rejects empty input', () async {
      await expectAuthFailure(
        repo.login('', ''),
        AuthFailure.invalidCredentials,
      );
    });

    test('rejects inactive accounts even with the right password', () async {
      await (db.update(db.users)).write(
        const UsersCompanion(isActive: Value(false)),
      );
      await expectAuthFailure(
        repo.login('owner', 'correct-horse'),
        AuthFailure.accountInactive,
      );
    });

    test('locks after 5 failures and unlocks after the window', () async {
      for (var i = 0; i < AuthRepository.maxFailedAttempts; i++) {
        await expectAuthFailure(
          repo.login('owner', 'bad-$i'),
          AuthFailure.invalidCredentials,
        );
      }
      // Locked: even the correct password is refused.
      await expectAuthFailure(
        repo.login('owner', 'correct-horse'),
        AuthFailure.accountLocked,
      );

      now = now.add(AuthRepository.lockoutWindow + const Duration(minutes: 1));
      final user = await repo.login('owner', 'correct-horse');
      expect(user.username, 'owner');
    });

    test('a successful sign-in resets the failure count', () async {
      for (var i = 0; i < AuthRepository.maxFailedAttempts - 1; i++) {
        await expectAuthFailure(
          repo.login('owner', 'bad-$i'),
          AuthFailure.invalidCredentials,
        );
      }
      now = now.add(const Duration(seconds: 5));
      await repo.login('owner', 'correct-horse');
      now = now.add(const Duration(seconds: 5));
      // One more failure must not trigger a lockout.
      await expectAuthFailure(
        repo.login('owner', 'bad-again'),
        AuthFailure.invalidCredentials,
      );
      now = now.add(const Duration(seconds: 5));
      await repo.login('owner', 'correct-horse');
    });
  });
}
