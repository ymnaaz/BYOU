import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Utilitas hashing & verifikasi password berbasis salted iterated sponge (256-bit)
/// tanpa dependensi eksternal, dengan dukungan backward-compatibility untuk data
/// plaintext lama agar akun eksisting tetap bisa login lalu otomatis ter-upgrade.
class PasswordSecurityHelper {
  static const String _prefix = 'ckhash_v1';
  static const int _defaultIterations = 4096;
  static const int _saltByteLength = 16;

  /// Mengembalikan `true` jika nilai tersimpan sudah menggunakan format hash COCOKIN.
  static bool isHashed(String storedValue) {
    final parts = storedValue.split(r'$');
    return parts.length == 4 &&
        parts[0] == _prefix &&
        int.tryParse(parts[1]) != null &&
        parts[2].isNotEmpty &&
        parts[3].length == 64;
  }

  /// Membuat hash password baru dengan random salt per password.
  static String hashPassword(
    String plainPassword, {
    int iterations = _defaultIterations,
    String? saltHexOverride,
  }) {
    final saltHex = saltHexOverride ?? _generateSaltHex(_saltByteLength);
    final digestHex = _deriveDigestHex(
      plainPassword: plainPassword,
      saltHex: saltHex,
      iterations: iterations,
    );
    return '$_prefix\$$iterations\$$saltHex\$$digestHex';
  }

  /// Memverifikasi kecocokan [inputPassword] terhadap [storedPassword].
  /// Mendukung format hash (`ckhash_v1$...`) maupun plaintext lama (legacy).
  static bool verifyPassword(String inputPassword, String storedPassword) {
    if (storedPassword.isEmpty) return false;
    if (isHashed(storedPassword)) {
      final parts = storedPassword.split(r'$');
      final iterations = int.tryParse(parts[1]) ?? _defaultIterations;
      final saltHex = parts[2];
      final expectedHex = parts[3];
      final actualHex = _deriveDigestHex(
        plainPassword: inputPassword,
        saltHex: saltHex,
        iterations: iterations,
      );
      return _constantTimeEquals(actualHex, expectedHex);
    }
    // Kompatibilitas mundur untuk akun legacy yang masih tersimpan plaintext
    return _constantTimeEquals(inputPassword, storedPassword);
  }

  /// Menandakan apakah nilai tersimpan perlu di-upgrade ke format hash baru.
  static bool needsRehash(String storedPassword) {
    return !isHashed(storedPassword);
  }

  static String _generateSaltHex(int byteLength) {
    final random = Random.secure();
    final buffer = StringBuffer();
    for (int i = 0; i < byteLength; i++) {
      buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    final maxLen = aBytes.length > bBytes.length ? aBytes.length : bBytes.length;
    int diff = aBytes.length ^ bBytes.length;
    for (int i = 0; i < maxLen; i++) {
      final av = i < aBytes.length ? aBytes[i] : 0;
      final bv = i < bBytes.length ? bBytes[i] : 0;
      diff |= av ^ bv;
    }
    return diff == 0;
  }

  static String _deriveDigestHex({
    required String plainPassword,
    required String saltHex,
    required int iterations,
  }) {
    final inputBytes = utf8.encode('$saltHex:$plainPassword:cocokin_auth_v1');
    final state = Uint32List.fromList(<int>[
      0x243F6A88,
      0x85A308D3,
      0x13198A2E,
      0x03707344,
      0xA4093822,
      0x299F31D0,
      0x082EFA98,
      0xEC4E6C89,
    ]);

    _absorb(state, inputBytes);
    final rounds = iterations < 1 ? 1 : iterations;
    for (int iter = 0; iter < rounds; iter++) {
      state[iter & 7] = (state[iter & 7] ^ ((iter + 1) * 0x9E3779B9)) & 0xFFFFFFFF;
      _permute(state);
    }

    final buffer = StringBuffer();
    for (int i = 0; i < state.length; i++) {
      buffer.write(state[i].toRadixString(16).padLeft(8, '0'));
    }
    return buffer.toString();
  }

  static void _absorb(Uint32List state, List<int> data) {
    int lane = 0;
    for (int i = 0; i < data.length; i++) {
      final shift = (i % 4) * 8;
      state[lane] = (state[lane] ^ ((data[i] & 0xFF) << shift)) & 0xFFFFFFFF;
      if (i % 4 == 3) {
        lane = (lane + 1) & 7;
        if (lane == 0) {
          _permute(state);
        }
      }
    }
    state[lane] = (state[lane] ^ (data.length * 0x85EBCA6B)) & 0xFFFFFFFF;
    _permute(state);
  }

  static void _permute(Uint32List s) {
    for (int r = 0; r < 6; r++) {
      for (int i = 0; i < 8; i++) {
        final next = (i + 1) & 7;
        final prev = (i + 7) & 7;
        int v = (s[i] + s[next] + ((r + 1) * 0x7F4A7C15)) & 0xFFFFFFFF;
        v = _rotl32(v, ((i * 5 + r * 3) % 31) + 1);
        v = (v ^ s[prev]) & 0xFFFFFFFF;
        s[i] = v;
      }
    }
  }

  static int _rotl32(int value, int shift) {
    final masked = value & 0xFFFFFFFF;
    return ((masked << shift) | (masked >>> (32 - shift))) & 0xFFFFFFFF;
  }
}
