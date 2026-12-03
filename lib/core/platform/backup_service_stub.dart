import '../database/app_database.dart';

Future<String> createLocalBackup(AppDatabase db) async {
  throw UnsupportedError('Local file backup is available in Windows and Android builds.');
}

Future<String?> restoreLocalBackup(AppDatabase db) async {
  throw UnsupportedError('Local file restore is available in Windows and Android builds.');
}
