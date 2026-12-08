import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

/// Logo and footer note printed on bills. Stored in the `app_preferences`
/// table, so no database migration is needed.
class InvoiceBranding {
  InvoiceBranding(this.db);
  final AppDatabase db;

  static const _logoKey = 'invoice_logo_b64';
  static const _footerKey = 'invoice_footer';
  static const maxLogoBytes = 1500 * 1024;

  Future<void> _ensureTable() => db.customStatement(
      'CREATE TABLE IF NOT EXISTS app_preferences (pref_key TEXT PRIMARY KEY, pref_value TEXT NOT NULL)');

  Future<String?> _get(String key) async {
    await _ensureTable();
    final row = await db.customSelect(
      'SELECT pref_value FROM app_preferences WHERE pref_key=?',
      variables: [Variable.withString(key)],
    ).getSingleOrNull();
    return row?.data['pref_value'] as String?;
  }

  Future<void> _set(String key, String value) async {
    await _ensureTable();
    await db.customStatement(
      'INSERT OR REPLACE INTO app_preferences(pref_key,pref_value) VALUES(?,?)',
      [key, value],
    );
  }

  Future<void> _remove(String key) async {
    await _ensureTable();
    await db.customStatement(
        'DELETE FROM app_preferences WHERE pref_key=?', [key]);
  }

  Future<Uint8List?> loadLogo() async {
    final b64 = await _get(_logoKey);
    if (b64 == null || b64.isEmpty) return null;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLogo(Uint8List bytes) {
    if (bytes.length > maxLogoBytes) {
      throw ArgumentError('Logo is too large. Please use an image under 1.5 MB.');
    }
    return _set(_logoKey, base64Encode(bytes));
  }

  Future<void> removeLogo() => _remove(_logoKey);

  Future<String> loadFooter() async => (await _get(_footerKey)) ?? '';

  Future<void> saveFooter(String text) =>
      text.trim().isEmpty ? _remove(_footerKey) : _set(_footerKey, text.trim());
}
