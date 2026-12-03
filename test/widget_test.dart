import 'package:flutter_test/flutter_test.dart';
import 'package:universal_billing/core/theme/app_theme.dart';

void main() {
  test('light and dark application themes are configured', () {
    expect(AppTheme.light().useMaterial3, isTrue);
    expect(AppTheme.dark().useMaterial3, isTrue);
  });
}
