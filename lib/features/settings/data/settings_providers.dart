import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import 'settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(auditServiceProvider),
  ),
);

final settingsProvider = StreamProvider<BusinessProfile>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(),
);

final themeModeProvider = Provider<ThemeMode>((ref) {
  final mode = ref.watch(
    settingsProvider.select((s) => s.valueOrNull?.themeMode ?? 'system'),
  );
  return switch (mode) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
});
