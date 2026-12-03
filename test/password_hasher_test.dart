import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:universal_billing/core/security/password_hasher.dart';

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('PBKDF2-HMAC-SHA256', () {
    test('matches published test vector (1 iteration)', () {
      final out =
          PasswordHasher.derive('password', utf8.encode('salt'), 1, 32);
      expect(
        _hex(out),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );
    });

    test('matches published test vector (2 iterations)', () {
      final out =
          PasswordHasher.derive('password', utf8.encode('salt'), 2, 32);
      expect(
        _hex(out),
        'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      );
    });
  });

  group('PasswordHasher', () {
    final hasher = PasswordHasher(iterations: 500);

    test('verifies the right password and rejects a wrong one', () {
      final stored = hasher.hash('s3cret-pass');
      expect(hasher.verify('s3cret-pass', stored), isTrue);
      expect(hasher.verify('s3cret-pasS', stored), isFalse);
      expect(hasher.verify('', stored), isFalse);
    });

    test('uses a fresh salt for every hash', () {
      expect(hasher.hash('same'), isNot(hasher.hash('same')));
    });

    test('never stores the plain password', () {
      expect(hasher.hash('visible-password'), isNot(contains('visible')));
    });

    test('rejects malformed stored values instead of throwing', () {
      expect(hasher.verify('x', ''), isFalse);
      expect(hasher.verify('x', 'plain-text'), isFalse);
      expect(hasher.verify('x', r'pbkdf2-sha256$abc$AAAA$AAAA'), isFalse);
      expect(hasher.verify('x', r'pbkdf2-sha256$10$!!!$!!!'), isFalse);
      expect(hasher.verify('x', r'other$10$AAAA$AAAA'), isFalse);
    });

    test('honours the iteration count stored in the hash', () {
      final stored = PasswordHasher(iterations: 100).hash('abc123');
      expect(hasher.verify('abc123', stored), isTrue);
    });
  });
}
