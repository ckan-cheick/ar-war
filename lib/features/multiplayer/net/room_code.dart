/// Code de partie court, calculé depuis l'adresse Wi-Fi de l'hôte : 4 caractères sur un réseau domestique.
/// Aucun serveur n'est nécessaire : le code EST l'adresse.
abstract final class RoomCode {
  static const _alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'; // sans 0/O ni 1/I

  static List<int>? _parse(String ip) {
    final p = ip.split('.').map(int.tryParse).toList();
    if (p.length != 4 || p.any((e) => e == null || e < 0 || e > 255)) return null;
    return p.cast<int>();
  }

  static int _check(int v, int mask) => (v ^ (v >> 5) ^ (v >> 11) ^ (v >> 17) ^ 0x2D) & mask;

  static String _write(int v, int chars) {
    final b = StringBuffer();
    for (var i = chars - 1; i >= 0; i--) {
      b.write(_alphabet[(v >> (5 * i)) & 31]);
    }
    return b.toString();
  }

  static String? encode(String ip) {
    final p = _parse(ip);
    if (p == null) return null;
    if (p[0] == 192 && p[1] == 168) {
      final v = p[2] << 8 | p[3];
      return _write(_check(v, 15) << 16 | v, 4);
    }
    if (p[0] == 10 || p[0] == 172 && p[1] >= 16 && p[1] < 32) {
      final v = (p[0] == 10 ? p[1] : p[1] - 16) << 16 | p[2] << 8 | p[3];
      return _write((p[0] == 10 ? 0 : 1) << 28 | _check(v, 15) << 24 | v, 6);
    }
    final v = p[0] << 24 | p[1] << 16 | p[2] << 8 | p[3];
    return _write(_check(v, 255) << 32 | v, 8);
  }

  /// Null si le code est mal recopié (somme de contrôle incorrecte).
  static String? decode(String code) {
    final c = code.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    var v = 0;
    for (final ch in c.split('')) {
      final i = _alphabet.indexOf(ch);
      if (i < 0) return null;
      v = v << 5 | i;
    }
    switch (c.length) {
      case 4:
        final a = v & 0xFFFF;
        return v >> 16 == _check(a, 15) ? '192.168.${a >> 8}.${a & 255}' : null;
      case 6:
        final a = v & 0xFFFFFF, kind = v >> 28;
        if (kind > 1 || (v >> 24 & 15) != _check(a, 15)) return null;
        return '${kind == 0 ? '10.${a >> 16}' : '172.${(a >> 16) + 16}'}.${a >> 8 & 255}.${a & 255}';
      case 8:
        final a = v & 0xFFFFFFFF;
        return v >> 32 == _check(a, 255) ? '${a >> 24}.${a >> 16 & 255}.${a >> 8 & 255}.${a & 255}' : null;
    }
    return null;
  }
}
