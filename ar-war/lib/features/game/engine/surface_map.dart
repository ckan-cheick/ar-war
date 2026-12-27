import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/visual_gyro.dart';

/// Impact à poser : point touché et verticale, dans le repère de la caméra (X à droite, Y en bas, Z devant) de l'image [frame].
typedef NewMark = ({int id, int frame, V3 at, V3 up, bool floor});

/// Impact suivi, dans le repère de la caméra de la dernière image. [normal] s'éloigne du joueur.
///
/// [held] : nombre d'images depuis que le mur est reconnu sans interruption.
typedef TrackedMark = ({int id, int surface, V3 at, V3 normal, int held});

V3 _turn(Mat3 m, V3 p) => V3(m[0] * p.x + m[1] * p.y + m[2] * p.z, m[3] * p.x + m[4] * p.y + m[5] * p.z, m[6] * p.x + m[7] * p.y + m[8] * p.z);

/// Points contrastés de l'image de référence, à une taille donnée.
class _Points {
  _Points(int n) : x = Float32List(n), y = Float32List(n), i = Float32List(n), w = Float32List(n), g = Float32List(n);
  final Float32List x, y, i, w, g;
  int n = 0;
}

/// Un mur (ou le sol) suivi d'un seul bloc.
///
/// Tout point du plan de l'image de référence se retrouve dans l'image actuelle par une rotation, un déplacement et
/// l'inclinaison du plan. Un mur est supposé vertical : il ne reste que son angle à découvrir, ce que le jeu fait dès que
/// le joueur se déplace.
class Surface {
  Surface._(this.id, this.floor, this._key, this._focal, this._n, this._side, this._d);
  final int id;
  final bool floor;
  List<LumaLevel> _key;
  double _focal; // focale de l'image de référence, rapportée à sa largeur
  V3 _n, _side; // normale du plan et direction horizontale du mur, vues de la référence
  double _d; // distance du plan, en mètres (estimée : l'échelle réelle est inconnue)
  double _known = 8; // certitude sur l'angle du mur
  double _angle = 0;

  Mat3 _r = _identity();
  V3 _t = V3.zero; // déplacement, en fraction de _d
  double _gain = 1, _bias = 0;
  final marks = <int, V3>{};
  final _points = <_Points>[];

  bool locked = true;
  int lost = 0, held = 100;
  double quality = 1;

  static Mat3 _identity() => Float64List(9)
    ..[0] = 1
    ..[4] = 1
    ..[8] = 1;

  /// Angle estimé entre le mur et le plan d'abord supposé (face au joueur).
  double get angle => _angle;

  /// Null si l'image n'a pas assez de détails pour être suivie.
  static Surface? create(int id, List<LumaLevel> levels, double zoom, NewMark m, V3 at, V3 up) {
    // Hors de l'image, il n'y a rien à reconnaître.
    final half = .5 / (VisualGyro.focalPerWidth * zoom);
    if (at.z < .1 || (at.x / at.z).abs() > half || (at.y / at.z).abs() > half * .56) return null;
    final ray = at.normalized;
    var n = m.floor ? -up : ray - up * up.dot(ray);
    if (n.length < .1) return null;
    n = n.normalized;
    final d = n.dot(at);
    if (d < .2) return null;
    final s = Surface._(id, m.floor, _copy(levels), VisualGyro.focalPerWidth * zoom, n, up.cross(n).normalized, d);
    s.marks[m.id] = at;
    return s._select() ? s : null;
  }

  static List<LumaLevel> _copy(List<LumaLevel> l) => [for (final e in l) LumaLevel.of(e.w, e.h, Float32List.fromList(e.px))..gradients()];

  /// Choisit les points utiles : contrastés, et surtout autour des impacts.
  bool _select() {
    double cx = 0, cy = 0;
    for (final p in marks.values) {
      cx += p.x / p.z / marks.length;
      cy += p.y / p.z / marks.length;
    }
    _points.clear();
    double xx = 0, yy = 0, xy = 0;
    for (var l = 0; l < 3; l++) {
      final a = _key[l], f = _focal * a.w, inv = 1 / f, ox = a.w / 2 - .5, oy = a.h / 2 - .5;
      const cap = 1400;
      var total = 0;
      bool good(int k) => a.gx[k] * a.gx[k] + a.gy[k] * a.gy[k] > 5;
      for (var k = 0; k < a.px.length; k++) {
        if (good(k)) total++;
      }
      final out = _Points(math.min(cap, total));
      // Répartition régulière quand il y en a trop.
      var acc = 0.0;
      final keep = total <= cap ? 1.0 : cap / total;
      for (var j = 1; j < a.h - 1; j++) {
        for (var i = 1; i < a.w - 1; i++) {
          final k = j * a.w + i;
          if (!good(k)) continue;
          acc += keep;
          if (acc < 1 || out.n >= out.x.length) continue;
          acc -= 1;
          final x = (i - ox) * inv, y = (j - oy) * inv, q = (x - cx) * (x - cx) + (y - cy) * (y - cy);
          final w = .12 + .88 * math.exp(-q / .14), n = out.n++;
          out.x[n] = x;
          out.y[n] = y;
          out.i[n] = a.px[k];
          out.w[n] = w;
          out.g[n] = a.gx[k] * a.gx[k] + a.gy[k] * a.gy[k];
          if (l == 1) {
            xx += w * a.gx[k] * a.gx[k];
            yy += w * a.gy[k] * a.gy[k];
            xy += w * a.gx[k] * a.gy[k];
          }
        }
      }
      _points.add(out);
    }
    // Des lignes toutes parallèles, ou presque rien : le mur pourrait glisser sans qu'on le voie.
    final t = xx + yy, smallest = (t - math.sqrt(math.max(0, t * t - 4 * (xx * yy - xy * xy)))) / 2;
    return _points[1].n >= 40 && smallest > 150;
  }

  /// Position actuelle d'un point de la référence.
  V3 _now(V3 p) => _turn(_r, p) + _t * _d;
  V3 get normal => _turn(_r, _n);
  double get _dNow => _d * (1 + normal.dot(_t));

  Iterable<TrackedMark> get tracked => marks.entries.map((e) => (id: e.key, surface: id, at: _now(e.value), normal: normal, held: held));

  /// Pose un impact de plus sur ce plan, si le rayon le touche dans la zone connue.
  bool adopt(int mark, V3 ray) {
    if (!locked) return false;
    final n = normal, down = n.dot(ray);
    if (down < .05) return false;
    final hit = ray * (_dNow / down), k = _turn(transposed(_r), hit - _t * _d);
    if (k.z < .1) return false;
    final half = .5 / _focal, x = k.x / k.z, y = k.y / k.z;
    if (x.abs() > half * .95 || y.abs() > half * .54) return false;
    final near = marks.values.map((p) => math.sqrt(math.pow(p.x / p.z - x, 2) + math.pow(p.y / p.z - y, 2))).reduce(math.min);
    if (near > .45) return false;
    marks[mark] = k;
    if (near > .08) _select();
    return true;
  }

  /// Fait avancer la prévision avec la rotation mesurée sur toute l'image.
  void predict(Mat3? step) {
    if (step == null) return;
    final b = transposed(step);
    _r = mul(b, _r);
    _t = _turn(b, _t);
  }

  /// Le centre des impacts est-il à l'écran ?
  bool inView(double focal) {
    var c = V3.zero;
    for (final p in marks.values) {
      c = c + _now(p);
    }
    final half = .5 / focal;
    return c.z > .1 && (c.x / c.z).abs() < half * 1.15 && (c.y / c.z).abs() < half * .75;
  }

  /// Retrouve le mur dans l'image actuelle.
  void track(List<LumaLevel> cur, double zoom) {
    final focal = VisualGyro.focalPerWidth * zoom, r0 = _r, t0 = _t, wasLocked = locked;
    if (!locked) _shift(cur[2], focal);
    for (var l = locked ? 1 : 2; l >= 0; l--) {
      final rounds = l == 2 ? 8 : l == 1 ? 5 : 3;
      for (var i = 0; i < rounds; i++) {
        final move = _solve(cur[l], _points[l], focal, r0, t0);
        if (move < 0) break;
        if (move < 4e-5) break;
      }
    }
    quality = _check(cur[1], focal);
    // Un écart énorme avec le mouvement général de l'image trahit une fausse reconnaissance.
    final c = marks.values.first, a = _now(c), b = _turn(r0, c) + t0 * _d;
    final jump = a.z < .1 || b.z < .1 ? 9.0 : math.sqrt(math.pow(a.x / a.z - b.x / b.z, 2) + math.pow(a.y / a.z - b.y / b.z, 2));
    if (quality < (wasLocked ? .55 : .68) || jump > (wasLocked ? .12 : .4) || _dNow < _d * .25 || _dNow > _d * 4) {
      _r = r0;
      _t = t0;
      locked = false;
      lost++;
      return;
    }
    locked = true;
    held = wasLocked ? held + 1 : 0;
    lost = 0;
    if (!floor) _tilt(cur[1], _points[1], focal);
    // Beaucoup plus près ou plus loin : l'image de référence n'a plus la bonne taille.
    final scale = a.z / c.z * _focal / focal;
    if (quality > .72 && (scale < .72 || scale > 1.4) && inView(focal * 1.5)) _rekey(cur, focal);
  }

  void _rekey(List<LumaLevel> cur, double focal) {
    final oldKey = _key, oldFocal = _focal, oldMarks = Map.of(marks);
    final n = normal, side = _turn(_r, _side), d = _dNow;
    marks.updateAll((_, p) => _now(p));
    _key = _copy(cur);
    _focal = focal;
    if (!_select()) {
      _key = oldKey;
      _focal = oldFocal;
      marks.addAll(oldMarks);
      _select();
      return;
    }
    _n = n;
    _side = side;
    _d = d;
    _r = _identity();
    _t = V3.zero;
    _gain = 1;
    _bias = 0;
  }

  /// Une étape d'ajustement de la rotation et du déplacement. Renvoie l'ampleur de la correction, négative si impossible.
  double _solve(LumaLevel b, _Points p, double focal, Mat3 r0, V3 t0) {
    // Sommes gardées dans des variables simples, sans tableau ni fonction interne : mêmes calculs, bien plus vite.
    double h00 = 0, h01 = 0, h02 = 0, h03 = 0, h04 = 0, h05 = 0, h11 = 0, h12 = 0, h13 = 0, h14 = 0, h15 = 0, h22 = 0, h23 = 0, h24 = 0, h25 = 0, h33 = 0, h34 = 0, h35 = 0, h44 = 0, h45 = 0, h55 = 0;
    double g0 = 0, g1 = 0, g2 = 0, g3 = 0, g4 = 0, g5 = 0;
    final f = focal * b.w, ox = b.w / 2 - .5, oy = b.h / 2 - .5, w = b.w, maxX = b.w - 2.001, maxY = b.h - 2.001;
    final r = _r, tx = _t.x, ty = _t.y, tz = _t.z, nx = _n.x, ny = _n.y, nz = _n.z, px = b.px, gxs = b.gx, gys = b.gy;
    final m0 = r[0], m1 = r[1], m2 = r[2], m3 = r[3], m4 = r[4], m5 = r[5], m6 = r[6], m7 = r[7], m8 = r[8];
    final xs = p.x, ys = p.y, lums = p.i, weights = p.w, contrasts = p.g, count = p.n, gain = _gain, bias = _bias;
    double sw = 0, sa = 0, sb = 0, saa = 0, sab = 0;
    var seen = 0;
    for (var i = 0; i < count; i++) {
      final x = xs[i], y = ys[i], s = nx * x + ny * y + nz;
      final a0 = m0 * x + m1 * y + m2 + tx * s, a1 = m3 * x + m4 * y + m5 + ty * s, a2 = m6 * x + m7 * y + m8 + tz * s;
      if (a2 < .05) continue;
      final z = 1 / a2, ux = a0 * z, uy = a1 * z, u = ux * f + ox, v = uy * f + oy;
      if (!(u >= 1 && v >= 1 && u < maxX && v < maxY)) continue;
      final ui = u.toInt(), vi = v.toInt(), k = vi * w + ui, fu = u - ui, fv = v - vi;
      // Un écart est toléré selon le contraste du point : décalé d'un pixel, un contour net change beaucoup.
      final p0 = px[k], p1 = px[k + w], pt = p0 + (px[k + 1] - p0) * fu, pl = p1 + (px[k + w + 1] - p1) * fu;
      final lum = lums[i], c = pt + (pl - pt) * fv, e = c - gain * lum - bias, near = 1 / (1 + e * e / (125 + contrasts[i])), q = near * near * weights[i], ql = q * lum;
      seen++;
      sw += q;
      sa += ql;
      sb += q * c;
      saa += ql * lum;
      sab += ql * c;
      // Variation du pixel quand le point 3D bouge.
      final u0 = gxs[k], u1 = gxs[k + w], ut = u0 + (gxs[k + 1] - u0) * fu, ul = u1 + (gxs[k + w + 1] - u1) * fu;
      final v0 = gys[k], v1 = gys[k + w], vt = v0 + (gys[k + 1] - v0) * fu, vl = v1 + (gys[k + w + 1] - v1) * fu;
      final dx = (ut + (ul - ut) * fv) * f * z, dy = (vt + (vl - vt) * fv) * f * z, dz = -(dx * ux + dy * uy);
      final j0 = dz * a1 - dy * a2, j1 = dx * a2 - dz * a0, j2 = dy * a0 - dx * a1, j3 = dx * s, j4 = dy * s, j5 = dz * s;
      final q0 = q * j0;
      g0 += q0 * e;
      h00 += q0 * j0;
      h01 += q0 * j1;
      h02 += q0 * j2;
      h03 += q0 * j3;
      h04 += q0 * j4;
      h05 += q0 * j5;
      final q1 = q * j1;
      g1 += q1 * e;
      h11 += q1 * j1;
      h12 += q1 * j2;
      h13 += q1 * j3;
      h14 += q1 * j4;
      h15 += q1 * j5;
      final q2 = q * j2;
      g2 += q2 * e;
      h22 += q2 * j2;
      h23 += q2 * j3;
      h24 += q2 * j4;
      h25 += q2 * j5;
      final q3 = q * j3;
      g3 += q3 * e;
      h33 += q3 * j3;
      h34 += q3 * j4;
      h35 += q3 * j5;
      final q4 = q * j4;
      g4 += q4 * e;
      h44 += q4 * j4;
      h45 += q4 * j5;
      final q5 = q * j5;
      g5 += q5 * e;
      h55 += q5 * j5;
    }
    if (seen < 30 || seen < count * .25) return -1;
    final h = Float64List(36)
      ..[0] = h00
      ..[1] = h01
      ..[2] = h02
      ..[3] = h03
      ..[4] = h04
      ..[5] = h05
      ..[7] = h11
      ..[8] = h12
      ..[9] = h13
      ..[10] = h14
      ..[11] = h15
      ..[14] = h22
      ..[15] = h23
      ..[16] = h24
      ..[17] = h25
      ..[21] = h33
      ..[22] = h34
      ..[23] = h35
      ..[28] = h44
      ..[29] = h45
      ..[35] = h55;
    final g = Float64List(6)
      ..[0] = g0
      ..[1] = g1
      ..[2] = g2
      ..[3] = g3
      ..[4] = g4
      ..[5] = g5;
    final va = saa - sa * sa / sw;
    _gain = va < 1 ? 1 : ((sab - sa * sb / sw) / va).clamp(.6, 1.6);
    _bias = (sb - _gain * sa) / sw;
    // Un petit pas de côté et une petite rotation se ressemblent : en cas de doute, rester près de la prévision.
    final back = [_t.x - t0.x, _t.y - t0.y, _t.z - t0.z];
    for (var m = 0; m < 6; m++) {
      h[m * 7] = h[m * 7] * 1.0005 + (m < 3 ? 2e3 : 1.5e4);
      if (m > 2) g[m] += 1.5e4 * back[m - 3];
    }
    final d = _cholesky(h, g, 6);
    if (d == null) return -1;
    final turn = rotation(-d[0], -d[1], -d[2]);
    _r = clean(mul(turn, _r));
    _t = _turn(turn, _t) - V3(d[3], d[4], d[5]);
    var move = 0.0;
    for (final v in d) {
      move += v.abs();
    }
    return move;
  }

  /// Affine l'angle du mur : quand on se déplace, le côté proche défile plus vite que le côté lointain.
  void _tilt(LumaLevel b, _Points p, double focal) {
    if (_t.length < .03) return;
    double h00 = 0, h01 = 0, h02 = 0, h03 = 0, h04 = 0, h05 = 0, h11 = 0, h12 = 0, h13 = 0, h14 = 0, h15 = 0, h22 = 0, h23 = 0, h24 = 0, h25 = 0, h33 = 0, h34 = 0, h35 = 0, h44 = 0, h45 = 0, h55 = 0;
    double g0 = 0, g1 = 0, g2 = 0, g3 = 0, g4 = 0, g5 = 0;
    double c0 = 0, c1 = 0, c2 = 0, c3 = 0, c4 = 0, c5 = 0, hh = 0, gg = 0;
    final f = focal * b.w, ox = b.w / 2 - .5, oy = b.h / 2 - .5, w = b.w, maxX = b.w - 2.001, maxY = b.h - 2.001, r = _r;
    final m0 = r[0], m1 = r[1], m2 = r[2], m3 = r[3], m4 = r[4], m5 = r[5], m6 = r[6], m7 = r[7], m8 = r[8];
    final tx = _t.x, ty = _t.y, tz = _t.z, nx = _n.x, ny = _n.y, nz = _n.z, sx = _side.x, sy = _side.y, sz = _side.z;
    final px = b.px, gxs = b.gx, gys = b.gy, xs = p.x, ys = p.y, lums = p.i, weights = p.w, contrasts = p.g, count = p.n, gain = _gain, bias = _bias;
    for (var i = 0; i < count; i++) {
      final x = xs[i], y = ys[i], s = nx * x + ny * y + nz, m = sx * x + sy * y + sz;
      final a0 = m0 * x + m1 * y + m2 + tx * s, a1 = m3 * x + m4 * y + m5 + ty * s, a2 = m6 * x + m7 * y + m8 + tz * s;
      if (a2 < .05) continue;
      final z = 1 / a2, ux = a0 * z, uy = a1 * z, u = ux * f + ox, v = uy * f + oy;
      if (!(u >= 1 && v >= 1 && u < maxX && v < maxY)) continue;
      final ui = u.toInt(), vi = v.toInt(), k = vi * w + ui, fu = u - ui, fv = v - vi;
      final p0 = px[k], p1 = px[k + w], pt = p0 + (px[k + 1] - p0) * fu, pl = p1 + (px[k + w + 1] - p1) * fu;
      final e = pt + (pl - pt) * fv - gain * lums[i] - bias, near = 1 / (1 + e * e / (125 + contrasts[i])), q = near * near * weights[i];
      final u0 = gxs[k], u1 = gxs[k + w], ut = u0 + (gxs[k + 1] - u0) * fu, ul = u1 + (gxs[k + w + 1] - u1) * fu;
      final v0 = gys[k], v1 = gys[k + w], vt = v0 + (gys[k + 1] - v0) * fu, vl = v1 + (gys[k + w + 1] - v1) * fu;
      final dx = (ut + (ul - ut) * fv) * f * z, dy = (vt + (vl - vt) * fv) * f * z, dz = -(dx * ux + dy * uy);
      final j0 = dz * a1 - dy * a2, j1 = dx * a2 - dz * a0, j2 = dy * a0 - dx * a1, j3 = dx * s, j4 = dy * s, j5 = dz * s;
      final ja = (dx * tx + dy * ty + dz * tz) * m, qa = q * ja;
      hh += qa * ja;
      gg += qa * e;
      final q0 = q * j0;
      g0 += q0 * e;
      h00 += q0 * j0;
      h01 += q0 * j1;
      h02 += q0 * j2;
      h03 += q0 * j3;
      h04 += q0 * j4;
      h05 += q0 * j5;
      final q1 = q * j1;
      g1 += q1 * e;
      h11 += q1 * j1;
      h12 += q1 * j2;
      h13 += q1 * j3;
      h14 += q1 * j4;
      h15 += q1 * j5;
      final q2 = q * j2;
      g2 += q2 * e;
      h22 += q2 * j2;
      h23 += q2 * j3;
      h24 += q2 * j4;
      h25 += q2 * j5;
      final q3 = q * j3;
      g3 += q3 * e;
      h33 += q3 * j3;
      h34 += q3 * j4;
      h35 += q3 * j5;
      final q4 = q * j4;
      g4 += q4 * e;
      h44 += q4 * j4;
      h45 += q4 * j5;
      final q5 = q * j5;
      g5 += q5 * e;
      h55 += q5 * j5;
      c0 += q0 * ja;
      c1 += q1 * ja;
      c2 += q2 * ja;
      c3 += q3 * ja;
      c4 += q4 * ja;
      c5 += q5 * ja;
    }
    final h = Float64List(36)
      ..[0] = h00
      ..[1] = h01
      ..[2] = h02
      ..[3] = h03
      ..[4] = h04
      ..[5] = h05
      ..[7] = h11
      ..[8] = h12
      ..[9] = h13
      ..[10] = h14
      ..[11] = h15
      ..[14] = h22
      ..[15] = h23
      ..[16] = h24
      ..[17] = h25
      ..[21] = h33
      ..[22] = h34
      ..[23] = h35
      ..[28] = h44
      ..[29] = h45
      ..[35] = h55;
    final g = Float64List(6)
      ..[0] = g0
      ..[1] = g1
      ..[2] = g2
      ..[3] = g3
      ..[4] = g4
      ..[5] = g5;
    final c = Float64List(6)
      ..[0] = c0
      ..[1] = c1
      ..[2] = c2
      ..[3] = c3
      ..[4] = c4
      ..[5] = c5;
    for (var n = 0; n < 6; n++) {
      h[n * 7] = h[n * 7] * 1.0005 + 10;
    }
    final x = _cholesky(Float64List.fromList(h), c, 6);
    if (x == null) return;
    // Ce que l'angle explique et que ni la rotation ni le déplacement n'expliquent déjà.
    var info = hh, grad = gg;
    for (var n = 0; n < 6; n++) {
      info -= c[n] * x[n];
      grad -= g[n] * x[n];
    }
    if (info <= 1) return;
    // Pixels voisins très liés entre eux : on n'accorde qu'une petite part de leur poids apparent.
    final trust = info / 150;
    final da = (-grad / info * trust / (_known + trust)).clamp(-.06, .06);
    _known = math.min(_known + trust, 4000);
    final next = (_angle + da).clamp(-1.15, 1.15), step = next - _angle;
    _angle = next;
    final cos = math.cos(step), sin = math.sin(step), n = _n, side = _side;
    // Le mur pivote autour du premier impact, qui reste où il est à l'écran.
    final pivot = marks.values.first, ray = pivot * (1 / n.dot(pivot));
    _n = (n * cos + side * sin).normalized;
    _side = (side * cos - n * sin).normalized;
    final d = _d * _n.dot(ray);
    if (d < .15) return;
    final keep = _d;
    _d = d;
    _t = _t * (keep / d);
    marks.updateAll((_, p) => p * (_d / _n.dot(p)));
  }

  /// Cherche le mur un peu partout autour de la prévision, quand il a été perdu.
  void _shift(LumaLevel b, double focal) {
    final p = _points[2], f = focal * b.w, ox = b.w / 2 - .5, oy = b.h / 2 - .5;
    var best = double.infinity, bx = 0, by = 0;
    final us = Float32List(p.n), vs = Float32List(p.n);
    double ma = 0, mb = 0;
    for (var i = 0; i < p.n; i++) {
      final x = p.x[i], y = p.y[i], s = _n.x * x + _n.y * y + _n.z;
      final z = 1 / math.max(.05, _r[6] * x + _r[7] * y + _r[8] + _t.z * s);
      us[i] = (_r[0] * x + _r[1] * y + _r[2] + _t.x * s) * z * f + ox + .5;
      vs[i] = (_r[3] * x + _r[4] * y + _r[5] + _t.y * s) * z * f + oy + .5;
      ma += p.i[i] / p.n;
    }
    for (final v in b.px) {
      mb += v / b.px.length;
    }
    final px = b.px, bw = b.w, bh = b.h, lums = p.i, weights = p.w, count = p.n;
    for (var dy = -5; dy <= 5; dy++) {
      for (var dx = -8; dx <= 8; dx++) {
        double sum = 0, n = 0;
        for (var i = 0; i < count; i += 2) {
          final u = us[i] + dx, v = vs[i] + dy;
          if (!(u >= 0 && v >= 0 && u < bw && v < bh)) continue;
          final e = (px[v.toInt() * bw + u.toInt()] - mb - lums[i] + ma).abs(), weight = weights[i];
          sum += weight * (e < 30 ? e : 30.0);
          n += weight;
        }
        if (n < 8) continue;
        final score = sum / n + (dx * dx + dy * dy) * .01;
        if (score < best) {
          best = score;
          bx = dx;
          by = dy;
        }
      }
    }
    if (best.isInfinite) return;
    final turn = rotation(-math.atan(by / f), math.atan(bx / f), 0);
    _r = clean(mul(turn, _r));
    _t = _turn(turn, _t);
  }

  /// Part des détails du mur retrouvés à leur place, les plus proches des impacts comptant le plus.
  double _check(LumaLevel b, double focal) {
    final p = _points[1], f = focal * b.w, ox = b.w / 2 - .5, oy = b.h / 2 - .5, r = _r, w = b.w, maxX = b.w - 1.001, maxY = b.h - 1.001;
    final tx = _t.x, ty = _t.y, tz = _t.z, nx = _n.x, ny = _n.y, nz = _n.z, gain = _gain, bias = _bias;
    final q = b.px, xs = p.x, ys = p.y, lums = p.i, weights = p.w, contrasts = p.g, count = p.n;
    double all = 0, seen = 0, ok = 0;
    for (var i = 0; i < count; i++) {
      final x = xs[i], y = ys[i], weight = weights[i], s = nx * x + ny * y + nz;
      all += weight;
      final z = r[6] * x + r[7] * y + r[8] + tz * s;
      if (z < .05) continue;
      final u = (r[0] * x + r[1] * y + r[2] + tx * s) / z * f + ox, v = (r[3] * x + r[4] * y + r[5] + ty * s) / z * f + oy;
      if (!(u >= 0 && v >= 0 && u < maxX && v < maxY)) continue;
      seen += weight;
      final ui = u.toInt(), vi = v.toInt(), k = vi * w + ui, fu = u - ui, fv = v - vi, p0 = q[k], p1 = q[k + w];
      final top = p0 + (q[k + 1] - p0) * fu, low = p1 + (q[k + w + 1] - p1) * fu;
      final e = top + (low - top) * fv - gain * lums[i] - bias;
      if (e * e < .3 * contrasts[i] + 6) ok += weight;
    }
    return seen < all * .3 ? 0 : ok / seen;
  }

  static Float64List? _cholesky(Float64List h, Float64List g, int n) {
    final l = Float64List(n * n), x = Float64List(n);
    for (var i = 0; i < n; i++) {
      for (var j = 0; j <= i; j++) {
        var s = h[j * n + i];
        for (var k = 0; k < j; k++) {
          s -= l[i * n + k] * l[j * n + k];
        }
        if (i == j) {
          if (s <= 1e-9) return null;
          l[i * n + i] = math.sqrt(s);
        } else {
          l[i * n + j] = s / l[j * n + j];
        }
      }
    }
    for (var i = 0; i < n; i++) {
      var s = g[i];
      for (var k = 0; k < i; k++) {
        s -= l[i * n + k] * x[k];
      }
      x[i] = s / l[i * n + i];
    }
    for (var i = n - 1; i >= 0; i--) {
      var s = x[i];
      for (var k = i + 1; k < n; k++) {
        s -= l[k * n + i] * x[k];
      }
      x[i] = s / l[i * n + i];
    }
    return x;
  }
}

/// Tous les murs touchés pendant la partie.
class SurfaceMap {
  static const maxSurfaces = 8;
  final surfaces = <Surface>[];
  final _turns = <int, Mat3>{}; // orientation cumulée des dernières images
  Mat3 _total = Surface._identity();
  int _next = 1, _round = 0;

  /// Impacts rattachés à un mur, reconnu ou non dans la dernière image.
  Iterable<int> get owned => surfaces.expand((s) => s.marks.keys);

  /// Part de la correction à appliquer aux impacts d'un même mur, de (position affichée, position mesurée) : en dessous
  /// d'un pixel c'est du bruit, au-delà un vrai déplacement. Une seule valeur par mur, pour qu'il reste d'un bloc.
  /// Un mur qu'on vient de retrouver ([held] petit) se remet en place en douceur, sans saut.
  static double trust(Iterable<(V3, V3)> moves, {int held = 100}) {
    var gap = 0.0;
    for (final (from, to) in moves) {
      gap = math.max(gap, from.angleTo(to));
    }
    final k = (.35 + .65 * ((gap - .0005) / .0015).clamp(0.0, 1.0)).toDouble();
    return held < 8 ? math.min(k, .3 + held * .05) : k;
  }

  /// Traite une image déjà mesurée par [VisualGyro] ([step] : sa rotation). Renvoie les impacts des murs reconnus.
  List<TrackedMark> push(int frame, List<LumaLevel> cur, Mat3? step, {double zoom = 1, List<NewMark> add = const [], List<int> remove = const []}) {
    if (step != null) _total = clean(mul(_total, step));
    _turns[frame] = _total;
    if (_turns.length > 12) _turns.remove(_turns.keys.first);
    for (final s in surfaces) {
      remove.forEach(s.marks.remove);
    }
    surfaces.removeWhere((s) => s.marks.isEmpty);
    final focal = VisualGyro.focalPerWidth * zoom;
    _round++;
    var searching = false, slopes = false;
    for (final s in surfaces) {
      s.predict(step);
      if (!s.inView(focal)) {
        s.locked = false;
        continue;
      }
      // Un seul mur perdu à la fois, et pas à chaque image s'il reste introuvable.
      if (!s.locked) {
        if (searching || s.lost > 20 && _round % 4 != 0) continue;
        searching = true;
      }
      // Les pentes de l'image ne servent qu'à suivre un mur visible.
      if (!slopes) {
        slopes = true;
        for (final l in cur) {
          l.gradients();
        }
      }
      s.track(cur, zoom);
    }
    for (final m in add) {
      final from = _turns[m.frame] ?? _total, back = mul(transposed(_total), from);
      final at = _turn(back, m.at), up = _turn(back, m.up);
      if (surfaces.any((s) => s.floor == m.floor && s.adopt(m.id, at.normalized))) continue;
      // Mur déjà connu mais flou à cet instant : on réessaiera plutôt que de le créer en double.
      if (surfaces.any((s) => s.floor == m.floor && !s.locked && s.lost < 10 && s.inView(focal))) continue;
      final s = Surface.create(_next, cur, zoom, m, at, up);
      if (s == null) continue;
      _next++;
      surfaces.add(s);
      // Oublier d'abord un mur qu'on ne regarde pas.
      if (surfaces.length > maxSurfaces) surfaces.removeAt(math.max(0, surfaces.indexWhere((s) => !s.inView(focal))));
    }
    return [for (final s in surfaces) if (s.locked) ...s.tracked];
  }
}
