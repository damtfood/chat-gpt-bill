import '../../../core/database/app_database.dart';
import '../../../core/database/audit_service.dart';
import '../../../core/security/permissions.dart';
import '../../auth/domain/app_user.dart';

class PermissionDeniedException implements Exception {
  const PermissionDeniedException(this.permission);

  final String permission;

  @override
  String toString() => 'PermissionDeniedException($permission)';
}

class SettingsRepository {
  SettingsRepository(
    this._db,
    this._audit, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final AuditService _audit;
  final DateTime Function() _clock;

  Stream<BusinessProfile> watch() => (_db.select(_db.businessSettings)
        ..where((s) => s.id.equals(1)))
      .watchSingle();

  Future<BusinessProfile> get() => (_db.select(_db.businessSettings)
        ..where((s) => s.id.equals(1)))
      .getSingle();

  /// Saves [next] and records which fields changed in the audit log.
  Future<void> save(BusinessProfile next, {required AppUser actor}) async {
    if (!actor.can(Perm.settingsManage)) {
      throw const PermissionDeniedException(Perm.settingsManage);
    }
    await _db.transaction(() async {
      final before = await get();
      final changes = _diff(before, next);
      await _db.update(_db.businessSettings).replace(
            next.copyWith(id: 1, updatedAt: _clock()),
          );
      if (changes.isNotEmpty) {
        await _audit.log(
          'settings.updated',
          userId: actor.id,
          username: actor.username,
          entity: 'business_settings',
          entityId: '1',
          details: changes,
        );
      }
    });
  }

  static String _diff(BusinessProfile a, BusinessProfile b) {
    final oldJson = a.toJson();
    final newJson = b.toJson();
    final parts = <String>[];
    for (final key in newJson.keys) {
      if (key == 'id' || key == 'updatedAt') continue;
      if (oldJson[key] != newJson[key]) {
        parts.add('$key: ${oldJson[key]} -> ${newJson[key]}');
      }
    }
    final text = parts.join('; ');
    return text.length > 800 ? '${text.substring(0, 800)}...' : text;
  }
}
