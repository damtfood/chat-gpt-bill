import 'package:flutter/material.dart';

/// Peacock-teal base with a saffron marker. Neutral cool-paper surfaces keep
/// dense billing tables readable all day.
class AppColors {
  const AppColors._();

  static const peacock = Color(0xFF0E4D5C);
  static const peacockDeep = Color(0xFF083540);
  static const saffron = Color(0xFFE0A030);
  static const paper = Color(0xFFF3F6F5);
  static const inkDark = Color(0xFF0F1A1E);
}

class AppTheme {
  const AppTheme._();

  static const List<String> _fontFallback = [
    'Nirmala UI',
    'Noto Sans Tamil',
    'Latha',
    'Roboto',
  ];

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.peacock,
      brightness: Brightness.light,
    ).copyWith(primary: AppColors.peacock, secondary: AppColors.saffron);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.paper,
      fontFamilyFallback: _fontFallback,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.peacock,
      brightness: Brightness.dark,
    ).copyWith(secondary: AppColors.saffron);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.inkDark,
      fontFamilyFallback: _fontFallback,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }
}
