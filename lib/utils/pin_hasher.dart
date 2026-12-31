import 'dart:convert';

/// Lightweight device-local PIN hasher (no extra package dependency).
/// Uses salted iterative bit-mixing across four 32-bit state lanes so the
/// plaintext PIN is never stored in SharedPreferences.
class PinHasher {
  static const String _salt = 'CatatUang#LocalPinLock#v1:';

  static String hashPin(String pin) {
    final bytes = utf8.encode('$_salt${pin.trim()}');
    var a = 0x9E3779B9;
    var b = 0x85EBCA6B;
    var c = 0xC2B2AE35;
    var d = 0x27D4EB2F;

    for (var round = 0; round < 1024; round++) {
      for (var i = 0; i < bytes.length; i++) {
        final v = bytes[i] ^ ((round + i * 31) & 0xFF);
        a = _mix32(a ^ v, b);
        b = _mix32(b ^ (v << 8), c);
        c = _mix32(c ^ (v << 16), d);
        d = _mix32(d ^ (v << 24), a);
      }
      final t = a;
      a = _rotl32(b ^ round, 7);
      b = _rotl32(c ^ (round * 3), 13);
      c = _rotl32(d ^ (round * 7), 19);
      d = _rotl32(t ^ (round * 11), 5);
    }

    return '${_hex8(a)}${_hex8(b)}${_hex8(c)}${_hex8(d)}';
  }

  static bool verifyPin(String pin, String expectedHash) {
    if (expectedHash.isEmpty) return false;
    final actual = hashPin(pin);
    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }

  static int _mix32(int x, int y) {
    var z = (x + y) & 0xFFFFFFFF;
    z = ((z ^ (z >> 16)) * 0x45D9F3B) & 0xFFFFFFFF;
    z = ((z ^ (z >> 16)) * 0x45D9F3B) & 0xFFFFFFFF;
    return (z ^ (z >> 16)) & 0xFFFFFFFF;
  }

  static int _rotl32(int v, int shift) {
    final u = v & 0xFFFFFFFF;
    return (((u << shift) | (u >> (32 - shift))) & 0xFFFFFFFF);
  }

  static String _hex8(int v) =>
      (v & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0');
}
