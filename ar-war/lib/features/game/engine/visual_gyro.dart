import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ar_war/features/game/engine/math3d.dart';

/// Rotation 3×3 (ligne par ligne) dans le repère de l'image : X à droite, Y en bas, Z vers l'avant.
typedef Mat3 = Float64List;

Mat3 _identity() => Float64List(9)
  ..[0] = 1
  ..[4] = 1
  ..[8] = 1;

/// a × b.
Mat3 mul(Mat3 a, Mat3 b) {
  final m = Float64List(9);
  for (var i = 0; i < 3; i++) {
    for (var j = 0; j < 3; j++) {
      m[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j];
    }
  }
  return m;
}

Mat3 transposed(Mat3 a) => Float64List.fromList([a[0], a[3], a[6], a[1], a[4], a[7], a[2], a[5], a[8]]);

/// Rotation autour du vecteur (x, y, z), d’angle sa longueur.
Mat3 rotation(double x, double y, double z) {
  final a = math.sqrt(x * x + y * y + z * z);
  if (a < 1e-12) return _identity();
  final s = math.sin(a) / a, c = (1 - math.cos(a)) / (a * a);
  return Float64List.fromList([
    1 - c * (y * y + z * z), c * x * y - s * z, c * x * z + s * y, //
    c * x * y + s * z, 1 - c * (x * x + z * z), c * y * z - s * x,
    c * x * z - s * y, c * y * z + s * x, 1 - c * (x * x + y * y),
  ]);
}

/// Redresse une matrice : sans cela, les arrondis s'amplifient d'image en image et la rotation se déforme.
Mat3 clean(Mat3 m) {
  final a = V3(m[0], m[3], m[6]).normalized, b0 = V3(m[1], m[4], m[7]);
  final b = (b0 - a * a.dot(b0)).normalized, c = a.cross(b);
  return Float64List.fromList([a.x, b.x, c.x, a.y, b.y, c.y, a.z, b.z, c.z]);
}

/// Une image réduite (luminance) et ses gradients.
class LumaLevel {
  LumaLevel(this.w, this.h) : px = Float32List(w * h);
  LumaLevel.of(this.w, this.h, this.px);
  final int w, h;
  final Float32List px;
  late final gx = Float32List(w * h), gy = Float32List(w * h);

  void halveInto(LumaLevel o) {
    final from = px, to = o.px, w = this.w, ow = o.w;
    for (var j = 0; j < o.h; j++) {
      for (var i = 0; i < ow; i++) {
        final k = j * 2 * w + i * 2;
        to[j * ow + i] = (from[k] + from[k + 1] + from[k + w] + from[k + w + 1]) * .25;
      }
    }
  }

  void gradients() {
    // Champs lus une seule fois : dans une boucle par pixel, chaque relecture compte.
    final px = this.px, gx = this.gx, gy = this.gy, w = this.w;
    for (var j = 1; j < h - 1; j++) {
      for (var i = 1; i < w - 1; i++) {
        final k = j * w + i;
        gx[k] = (px[k + 1] - px[k - 1]) * .5;
        gy[k] = (px[k + w] - px[k - w]) * .5;
      }
    }
  }
}

class _Frame {
  _Frame(int w, int h) : levels = [LumaLevel(w, h), LumaLevel(w ~/ 2, h ~/ 2), LumaLevel(w ~/ 4, h ~/ 4)];
  final List<LumaLevel> levels;
}

/// Gyroscope visuel : mesure la rotation du téléphone entre deux images de la caméra.
///
/// Chaque image est comparée à une image repère, gardée tant qu'elle reste assez visible : un téléphone immobile ne
/// dérive donc pas. Les gens qui bougent devant le décor sont écartés par un poids robuste.
class VisualGyro {
  static const gridWidth = 160;

  /// Focale de la caméra rapportée à la largeur de l'image (champ d'environ 66°), la même que celle de l'affichage.
  static const focalPerWidth = .77;

  _Frame? _ref, _cur;
  Mat3 _r = _identity(), _velocity = _identity();
  double _zoom = 1;
  int _w = 0, _h = 0;

  /// Mesures de diagnostic.
  int frames = 0, good = 0;
  double inliers = 0;

  /// Dernière image reçue, redressée, en trois tailles. À lire avant le prochain [push].
  List<LumaLevel>? pyramid;

  void reset() => _ref = null;

  /// Ajoute une image (plan de luminance). Renvoie la rotation depuis l'image précédente, à appliquer à droite de
  /// l'orientation (voir [OrientationFusion]), ou null si elle n'est pas mesurable.
  Mat3? push(Uint8List luma, int width, int height, int stride, {int rotation = 0, double zoom = 1}) {
    final sideways = rotation % 180 != 0;
    final w = sideways ? height : width, h = sideways ? width : height;
    const gw = gridWidth;
    final gh = (gw * h ~/ w) & ~3;
    if (w < gw || luma.length < stride * height) return null;
    final small = LumaLevel(gw, gh);
    reduce(luma, width, height, stride, rotation, w, h, small);
    return pushSmall(small.px, gw, gh, zoom: zoom);
  }

  /// Comme [push], pour une image déjà redressée et réduite à [gridWidth] de large.
  Mat3? pushSmall(Float32List px, int w, int h, {double zoom = 1}) {
    frames++;
    if (_w != w || _h != h || _cur == null) {
      _w = w;
      _h = h;
      _cur = _Frame(w, h);
      _ref = null;
    }
    final cur = _cur!;
    cur.levels[0].px.setAll(0, px);
    cur.levels[0].halveInto(cur.levels[1]);
    cur.levels[1].halveInto(cur.levels[2]);
    pyramid = cur.levels;

    if (_ref == null || (zoom - _zoom).abs() > .01) {
      _zoom = zoom;
      _keep(cur);
      return null;
    }
    final focal = focalPerWidth * w * zoom;
    // Départ : on suppose que le mouvement continue. Si ça ne colle pas, on cherche partout.
    var r = _refine(cur, mul(_velocity, _r), focal);
    var q = _quality(cur, r, focal);
    if (q < .75) {
      final r2 = _refine(cur, _search(cur, focal), focal);
      final q2 = _quality(cur, r2, focal);
      if (q2 > q) {
        r = r2;
        q = q2;
      }
    }
    inliers = q;
    if (q < .6) {
      _keep(cur);
      return null;
    }
    good++;
    final step = mul(_r, transposed(r));
    _velocity = mul(r, transposed(_r));
    _r = r;
    // Repère trop décalé, tourné ou mal reconnu : l'image actuelle devient le repère.
    final shift = math.sqrt(r[2] * r[2] + r[5] * r[5]) * zoom, roll = r[3].abs();
    if (shift > .15 || roll > .15 || q < .72) _keep(cur, keepVelocity: true);
    return step;
  }

  void _keep(_Frame f, {bool keepVelocity = false}) {
    for (final l in f.levels) {
      l.gradients();
    }
    _cur = _ref ?? _Frame(_w, _h);
    _ref = f;
    _r = _identity();
    if (!keepVelocity) _velocity = _identity();
  }

  /// Réduit l'image en la redressant ; chaque case fait la moyenne de 16 points pour effacer le bruit.
  static void reduce(Uint8List b, int sw, int sh, int stride, int rotation, int w, int h, LumaLevel out) {
    // Pas dans la mémoire quand on avance d'un pixel à droite (dx) ou en bas (dy) de l'image redressée.
    final (o, dx, dy) = switch (rotation) {
      90 => ((sh - 1) * stride, -stride, 1),
      180 => ((sh - 1) * stride + sw - 1, -1, -stride),
      270 => (sw - 1, stride, -1),
      _ => (0, 1, stride),
    };
    // Même échelle dans les deux sens, centrée : étirer l'image fausserait les angles.
    final cx = w / out.w, top = (h - out.h * cx) / 2;
    final ix = Int32List(out.w * 4), iy = Int32List(out.h * 4);
    for (var i = 0; i < ix.length; i++) {
      ix[i] = ((i + .5) * cx / 4).floor() * dx;
    }
    for (var j = 0; j < iy.length; j++) {
      iy[j] = o + (top + (j + .5) * cx / 4).floor() * dy;
    }
    var k = 0;
    for (var j = 0; j < out.h; j++) {
      final a = iy[j * 4], c = iy[j * 4 + 1], d = iy[j * 4 + 2], e = iy[j * 4 + 3];
      for (var i = 0; i < out.w; i++) {
        var s = 0;
        for (var n = i * 4; n < i * 4 + 4; n++) {
          final x = ix[n];
          s += b[a + x] + b[c + x] + b[d + x] + b[e + x];
        }
        out.px[k++] = s / 16;
      }
    }
  }

  /// Ajuste la rotation (repère → image actuelle), du plus grossier au plus fin.
  Mat3 _refine(_Frame cur, Mat3 start, double focal) {
    var r = clean(start);
    for (var l = 2; l >= 0; l--) {
      final a = _ref!.levels[l], b = cur.levels[l];
      final f = focal / (1 << l), step = l == 0 ? 2 : 1, rounds = l == 2 ? 6 : 3;
      for (var n = 0; n < rounds; n++) {
        final d = _solve(a, b, r, f, step);
        if (d == null) return r;
        r = clean(mul(r, rotation(-d.$1, -d.$2, -d.$3)));
        if (d.$1.abs() + d.$2.abs() + d.$3.abs() < 2e-5) break;
      }
    }
    return r;
  }

  double _bias = 0;

  /// Une étape de Gauss-Newton : petite rotation qui réduit l'écart entre les deux images.
  (double, double, double)? _solve(LumaLevel a, LumaLevel b, Mat3 r, double f, int step) {
    final cx = a.w / 2 - .5, cy = a.h / 2 - .5, w = b.w, maxX = b.w - 1.001, maxY = b.h - 1.001, inv = 1 / f;
    double h00 = 0, h01 = 0, h02 = 0, h11 = 0, h12 = 0, h22 = 0, g0 = 0, g1 = 0, g2 = 0, sum = 0, sumW = 0;
    var n = 0;
    // Boucle la plus chaude du jeu (30 fois par seconde) : tout ce qui ne change pas est sorti, sans changer un seul calcul.
    final bias = _bias, aw = a.w, apx = a.px, agx = a.gx, agy = a.gy, bpx = b.px;
    final r0 = r[0], r2 = r[2], r3 = r[3], r5 = r[5], r6 = r[6], r8 = r[8];
    for (var j = 1; j < a.h - 1; j += step) {
      final y = (j - cy) * inv, r1y = r[1] * y, r4y = r[4] * y, r7y = r[7] * y, yy = 1 + y * y, row = j * aw;
      for (var i = 1; i < aw - 1; i += step) {
        final x = (i - cx) * inv;
        final z = 1 / (r6 * x + r7y + r8);
        final u = (r0 * x + r1y + r2) * z * f + cx, v = (r3 * x + r4y + r5) * z * f + cy;
        if (!(u >= 0 && v >= 0 && u < maxX && v < maxY)) continue;
        final ui = u.toInt(), vi = v.toInt(), k = vi * w + ui, fu = u - ui, fv = v - vi;
        final p = bpx[k], top = p + (bpx[k + 1] - p) * fu, q = bpx[k + w], low = q + (bpx[k + w + 1] - q) * fu;
        final at = row + i, raw = top + (low - top) * fv - apx[at], e = raw - bias;
        // Ce qui ne colle pas du tout (une personne qui passe) ne pèse presque plus rien.
        final near = 1 / (1 + e * e * .01), weight = near * near;
        sum += raw * weight;
        sumW += weight;
        n++;
        final gx = agx[at] * f, gy = agy[at] * f;
        final j0 = -gx * x * y - gy * yy, j1 = gx * (1 + x * x) + gy * x * y, j2 = -gx * y + gy * x;
        final w0 = weight * j0, w1 = weight * j1, w2 = weight * j2;
        h00 += w0 * j0;
        h01 += w0 * j1;
        h02 += w0 * j2;
        h11 += w1 * j1;
        h12 += w1 * j2;
        h22 += w2 * j2;
        g0 += w0 * e;
        g1 += w1 * e;
        g2 += w2 * e;
      }
    }
    if (n < a.w * a.h ~/ (step * step * 4)) return null;
    _bias = sum / sumW; // l'exposition automatique change la luminosité de toute l'image
    final c0 = h11 * h22 - h12 * h12, c1 = h02 * h12 - h01 * h22, c2 = h01 * h12 - h02 * h11;
    final det = h00 * c0 + h01 * c1 + h02 * c2;
    if (det.abs() < 1e-3) return null;
    final k = 1 / det;
    return (
      (c0 * g0 + c1 * g1 + c2 * g2) * k,
      (c1 * g0 + (h00 * h22 - h02 * h02) * g1 + (h01 * h02 - h00 * h12) * g2) * k,
      (c2 * g0 + (h01 * h02 - h00 * h12) * g1 + (h00 * h11 - h01 * h01) * g2) * k,
    );
  }

  /// Recherche complète d'un décalage, pour les gestes brusques.
  Mat3 _search(_Frame cur, double focal) {
    final a = _ref!.levels[2], b = cur.levels[2], w = a.w, h = a.h;
    double mean(LumaLevel l) => l.px.fold<double>(0, (s, v) => s + v) / l.px.length;
    final offset = mean(b) - mean(a);
    var best = double.infinity, bx = 0, by = 0;
    final rx = w * 3 ~/ 8, ry = h * 3 ~/ 8, apx = a.px, bpx = b.px;
    for (var dy = -ry; dy <= ry; dy++) {
      for (var dx = -rx; dx <= rx; dx++) {
        final x0 = math.max(0, -dx), x1 = math.min(w, w - dx), y0 = math.max(0, -dy), y1 = math.min(h, h - dy);
        var s = 0.0, n = 0;
        for (var y = y0; y < y1; y += 2) {
          for (var x = x0; x < x1; x += 2) {
            final e = (bpx[(y + dy) * w + x + dx] - apx[y * w + x] - offset).abs();
            s += e < 30 ? e : 30;
            n++;
          }
        }
        // À ressemblance égale, le plus petit mouvement gagne (murs de briques, carrelage).
        final score = s / n + (dx * dx + dy * dy) * .004;
        if (score < best) {
          best = score;
          bx = dx;
          by = dy;
        }
      }
    }
    final f = focal / 4;
    return rotation(-math.atan(by / f), math.atan(bx / f), 0);
  }

  /// Part des contours du repère retrouvés à leur place. 0 si l'image n'a pas assez de détails.
  double _quality(_Frame cur, Mat3 r, double focal) {
    final a = _ref!.levels[1], b = cur.levels[1], f = focal / 2;
    final cx = a.w / 2 - .5, cy = a.h / 2 - .5, w = b.w;
    var edges = 0, ok = 0, seen = 0;
    double xx = 0, yy = 0, xy = 0;
    final bias = _bias, aw = a.w, apx = a.px, agx = a.gx, agy = a.gy, bpx = b.px, maxX = b.w - 1.001, maxY = b.h - 1.001;
    final r0 = r[0], r2 = r[2], r3 = r[3], r5 = r[5], r6 = r[6], r8 = r[8];
    for (var j = 1; j < a.h - 1; j++) {
      final y = (j - cy) / f, r1y = r[1] * y, r4y = r[4] * y, r7y = r[7] * y, row = j * aw;
      for (var i = 1; i < aw - 1; i++) {
        final x = (i - cx) / f, z = 1 / (r6 * x + r7y + r8);
        final u = (r0 * x + r1y + r2) * z * f + cx, v = (r3 * x + r4y + r5) * z * f + cy;
        if (!(u >= 0 && v >= 0 && u < maxX && v < maxY)) continue;
        seen++;
        final at = row + i, gx = agx[at], gy = agy[at], g = gx * gx + gy * gy;
        if (g < 9) continue;
        edges++;
        xx += gx * gx;
        yy += gy * gy;
        xy += gx * gy;
        final ui = u.toInt(), vi = v.toInt(), k = vi * w + ui, fu = u - ui, fv = v - vi;
        final p = bpx[k], top = p + (bpx[k + 1] - p) * fu, q = bpx[k + w], low = q + (bpx[k + w + 1] - q) * fu;
        final e = top + (low - top) * fv - apx[at] - bias;
        if (e * e < .3 * g + 12) ok++;
      }
    }
    if (seen < a.w * a.h * .35 || edges < 60) return 0;
    // Des lignes toutes parallèles laissent glisser l'image dans leur sens sans qu'on le voie.
    final t = xx + yy, smallest = (t - math.sqrt(math.max(0, t * t - 4 * (xx * yy - xy * xy)))) / 2;
    return smallest < 500 ? 0 : ok / edges;
  }
}

/// Combine le gyroscope visuel et les capteurs d'un téléphone SANS gyroscope.
///
/// L'image donne le mouvement, l'accéléromètre l'horizon. Quand l'image ne permet pas de mesurer (noir, flou, mur uni),
/// la boussole prend le relais à partir de la dernière orientation sûre.
class OrientationFusion {
  CameraRig? _anchor, _sensor, _sensorAtAnchor;
  bool _healthy = false;
  double _sinceVisual = 9, _interval = 1 / 30;
  V3 _spin = V3.zero;
  Mat3? _ahead;

  /// Images ratées de suite.
  int _missed = 0;

  /// Horloge (secondes) : maintenant, et arrivée de la dernière image mesurée. Null : pas d'anticipation.
  double? _now, _imageAt;

  /// Le mouvement est-il mesuré par l'image en ce moment ?
  bool get tracking => _healthy && _sinceVisual < .2;

  /// Orientation au moment de la dernière image mesurée.
  CameraRig get measured {
    final a = _anchor, s = _sensor, sa = _sensorAtAnchor;
    if (a == null) return s ?? CameraRig.level;
    return tracking || s == null || sa == null ? a : _turn(a, _between(sa, s));
  }

  /// Orientation à afficher maintenant. L'image suivante apparaît à l'écran avant que sa mesure n'arrive : pendant ce
  /// court instant, on suppose que le geste continue.
  CameraRig get rig {
    final next = _ahead, r = measured, now = _now, at = _imageAt;
    if (next == null || now == null || at == null || !tracking) return r;
    final since = now - at;
    return since > _interval - .001 && since < _interval * 1.9 ? _turn(r, next) : r;
  }

  void sensor(CameraRig s) {
    _sensor = s;
    _anchor ??= s;
    _sensorAtAnchor ??= s;
  }

  /// Résultat d'une image : rotation mesurée, ou null si la mesure a échoué.
  void visual(Mat3? step, {double? at}) {
    final before = _imageAt;
    _imageAt = at;
    if (step == null && _healthy && _sinceVisual < .12 && _missed < 3) {
      // Une image floue isolée : le geste continue sur sa lancée. La boussole, imprécise, ferait sauter le décor.
      _missed++;
      _spin = _spin * .7;
      _ahead = null;
      _commit(_turn(measured, rotation(_spin.x, _spin.y, _spin.z)));
      _sinceVisual = 0;
      return;
    }
    if (step == null) {
      if (_healthy) _commit(measured);
      _healthy = false;
      _ahead = null;
      _spin = V3.zero;
      return;
    }
    // Au retour de l'image, on repart de l'orientation tenue par les capteurs.
    _commit(_turn(measured, step));
    // On n'anticipe que les gestes suivis : un tremblement change de sens à chaque image et serait amplifié.
    final spin = V3((step[7] - step[5]) / 2, (step[2] - step[6]) / 2, (step[3] - step[1]) / 2);
    final big = math.max(spin.dot(spin), _spin.dot(_spin)), steady = big < 1e-12 ? 0.0 : (spin.dot(_spin) / big).clamp(0.0, 1.0);
    _spin = spin;
    _ahead = rotation(spin.x * steady, spin.y * steady, spin.z * steady);
    if (at != null && before != null && at - before < .1) _interval += ((at - before).clamp(.015, .08) - _interval) * .1;
    _healthy = true;
    _missed = 0;
    _sinceVisual = 0;
  }

  void _commit(CameraRig r) {
    _anchor = r;
    _sensorAtAnchor = _sensor;
  }

  void tick(double dt, {double? now}) {
    _now = now;
    final was = tracking;
    if (was && _sinceVisual + dt >= .2) _commit(measured); // plus d'images : la boussole continue d'ici
    _sinceVisual += dt;
    final s = _sensor;
    if (s == null) return;
    // Où se trouve le haut selon l'accéléromètre, vu depuis notre orientation ?
    final c = measured;
    final up = c.right * s.right.z + c.up * s.up.z + c.forward * s.forward.z;
    final axis = up.cross(V3.up), sin = axis.length, angle = math.atan2(sin, up.z);
    // Un degré d'écart ne se voit pas, alors que le corriger sans cesse ferait vibrer tout le décor.
    if (sin < 1e-6 || tracking && angle < .02) return;
    // Correction lente : les secousses de la marche ne doivent pas faire tanguer le décor.
    final k = math.min(1.0, dt / (angle > .35 ? .25 : tracking ? 2.0 : .6)) * angle;
    final a = axis * (1 / sin);
    _anchor = CameraRig(right: _anchor!.right.rotated(a, k), up: _anchor!.up.rotated(a, k), forward: _anchor!.forward.rotated(a, k));
  }

  /// Rotation de a vers b, exprimée dans le repère de a.
  static Mat3 _between(CameraRig a, CameraRig b) {
    final m = Float64List(9), p = [a.right, -a.up, a.forward], q = [b.right, -b.up, b.forward];
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        m[i * 3 + j] = p[i].dot(q[j]);
      }
    }
    return m;
  }

  static CameraRig _turn(CameraRig c, Mat3 m) {
    final down = -c.up;
    final f = (c.right * m[2] + down * m[5] + c.forward * m[8]).normalized;
    final u = -(c.right * m[1] + down * m[4] + c.forward * m[7]);
    final r = f.cross(u).normalized;
    return CameraRig(right: r, up: r.cross(f), forward: f, focal: c.focal);
  }
}
