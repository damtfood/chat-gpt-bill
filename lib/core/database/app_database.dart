import 'package:drift/drift.dart';

import '../security/permissions.dart';
import 'connection/connection.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Roles,
    Permissions,
    RolePermissions,
    Users,
    BusinessSettings,
    AuditLogs,
    LoginAttempts,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Opens the persistent, platform-appropriate database
  /// (SQLite file on Windows/Android, IndexedDB/OPFS on web).
  AppDatabase.open() : super(openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedRolesAndPermissions();
        },
        // Future schema changes: add `onUpgrade` steps here. Phase 6 adds an
        // automatic backup before any migration runs.
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await into(businessSettings).insert(
            const BusinessSettingsCompanion(id: Value(1)),
            mode: InsertMode.insertOrIgnore,
          );
        },
      );

  Future<void> _seedRolesAndPermissions() async {
    await batch((b) {
      b.insertAll(permissions, [
        for (final p in kPermissionCatalog)
          PermissionsCompanion.insert(
            code: p.code,
            label: p.label,
            module: p.module,
          ),
      ]);
    });
    final idByCode = {
      for (final p in await select(permissions).get()) p.code: p.id,
    };
    for (final role in kSystemRoles) {
      final roleId = await into(roles).insert(
        RolesCompanion.insert(
          name: role.name,
          description: Value(role.description),
        ),
      );
      await batch((b) {
        b.insertAll(rolePermissions, [
          for (final code in role.permissions)
            RolePermissionsCompanion.insert(
              roleId: roleId,
              permissionId: idByCode[code]!,
            ),
        ]);
      });
    }
  }
}
