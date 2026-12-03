import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Salted PBKDF2-HMAC-SHA256 password hashing that works on every platform
/// (Windows, Android and Web) without native plugins.
///
/// Stored format: `pbkdf2-sha256$<iterations>$<salt b64>$<hash b64>`.
/// The iteration count is stored with each hash so it can be raised later.
class PasswordHasher {
  PasswordHasher({this.iterations = defaultIterations, Random? random})
      : _random = random ?? Random.secure();

  static const int defaultIterations = 25000;
  static const int _saltLength = 16;
  static const int _hashLength = 32;
  static const String _scheme = 'pbkdf2-sha256';

  final int iterations;
  final Random _random;

  String hash(String password) {
    final salt = Uint8List.fromList(
      List<int>.generate(_saltLength, (_) => _random.nextInt(256)),
    );
    final derived = derive(password, salt, iterations, _hashLength);
    return [
      _scheme,
      iterations.toString(),
      base64.encode(salt),
      base64.encode(derived),
    ].join(r'$');
  }

  bool verify(String password, String stored) {
    final parts = stored.split(r'$');
    if (parts.length != 4 || parts[0] != _scheme) return false;
    final count = int.tryParse(parts[1]);
    if (count == null || count < 1) return false;
    try {
      final salt = base64.decode(parts[2]);
      final expected = base64.decode(parts[3]);
      if (expected.isEmpty) return false;
      final actual = derive(password, salt, count, expected.length);
      return _constantTimeEquals(actual, expected);
    } on FormatException {
      return false;
    }
  }

  /// PBKDF2 (RFC 8018) with HMAC-SHA256 as the pseudo-random function.
  static Uint8List derive(
    String password,
    List<int> salt,
    int iterations,
    int length,
  ) {
    const hLen = 32;
    final hmac = Hmac(sha256, utf8.encode(password));
    final blocks = (length + hLen - 1) ~/ hLen;
    final out = BytesBuilder();
    for (var block = 1; block <= blocks; block++) {
      final input = Uint8List(salt.length + 4);
      input.setRange(0, salt.length, salt);
      input[salt.length] = (block >> 24) & 0xff;
      input[salt.length + 1] = (block >> 16) & 0xff;
      input[salt.length + 2] = (block >> 8) & 0xff;
      input[salt.length + 3] = block & 0xff;

      var u = Uint8List.fromList(hmac.convert(input).bytes);
      final t = Uint8List.fromList(u);
      for (var i = 1; i < iterations; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (var k = 0; k < hLen; k++) {
          t[k] ^= u[k];
        }
      }
      out.add(t);
    }
    return Uint8List.fromList(out.toBytes().sublist(0, length));
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
