import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

/// Signature des vêtements : 12 teintes + 4 niveaux de gris, calculée sur le buste dans l'image caméra (NV21).
/// Elle permet de reconnaître quel joueur est visé quand il y a plus de deux joueurs. Rien n'est enregistré ni envoyé hors du Wi-Fi local.
abstract final class ClothesSignature {
  static const hues = 12, greys = 4, length = hues + greys;

  /// [torso] est en pixels dans l'image REDRESSÉE (celle des points du corps) ; [rotation] = rotation appliquée au capteur (0, 90, 180, 270).
  static List<double>? fromNv21(Uint8List bytes, int width, int height, int stride, Rect torso, int rotation) {
    if (bytes.length < stride * height * 3 ~/ 2) return null;
    final bins = List<double>.filled(length, 0);
    var total = 0.0;
    const steps = 18;
    for (var i = 0; i < steps; i++) {
      for (var j = 0; j < steps; j++) {
        final raw = toSensor(Offset(torso.left + torso.width * (i + .5) / steps, torso.top + torso.height * (j + .5) / steps), width, height, rotation);
        final x = raw.dx.round(), y = raw.dy.round();
        if (x < 0 || y < 0 || x >= width || y >= height) continue;
        final luma = bytes[y * stride + x] / 255;
        final uv = stride * height + (y >> 1) * stride + (x & ~1);
        final v = (bytes[uv] - 128) / 128, u = (bytes[uv + 1] - 128) / 128;
        final chroma = math.sqrt(u * u + v * v);
        final colour = ((chroma - .06) / .10).clamp(0.0, 1.0);
        // Répartition douce entre deux cases voisines : un petit changement de lumière ne fait pas sauter la signature.
        final h = (math.atan2(v, u) + math.pi) / (2 * math.pi) * hues, h0 = h.floor();
        bins[h0 % hues] += colour * (1 - (h - h0));
        bins[(h0 + 1) % hues] += colour * (h - h0);
        final g = (luma * greys - .5).clamp(0.0, greys - 1.0), g0 = g.floor();
        bins[hues + g0] += (1 - colour) * (1 - (g - g0));
        if (g0 + 1 < greys) bins[hues + g0 + 1] += (1 - colour) * (g - g0);
        total++;
      }
    }
    if (total < 30) return null;
    return [for (final b in bins) b / total];
  }

  static Offset toSensor(Offset p, int w, int h, int rotation) => switch (rotation) {
        90 => Offset(p.dy, h - 1 - p.dx),
        180 => Offset(w - 1 - p.dx, h - 1 - p.dy),
        270 => Offset(w - 1 - p.dy, p.dx),
        _ => p,
      };

  /// 1 = identique, 0 = rien en commun (intersection d'histogrammes).
  static double similarity(List<double> a, List<double> b) {
    var s = 0.0;
    for (var i = 0; i < math.min(a.length, b.length); i++) {
      s += math.min(a[i], b[i]);
    }
    return s;
  }

  /// Joueur le plus ressemblant, ou null si aucun ne ressemble assez.
  static String? bestMatch(List<double> seen, Map<String, List<double>> known, {double minimum = .35}) {
    String? best;
    var score = minimum;
    for (final e in known.entries) {
      final s = similarity(seen, e.value);
      if (s > score) (best, score) = (e.key, s);
    }
    return best;
  }
}
