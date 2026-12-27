import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:isolate';
import 'dart:math' as math;

import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/surface_map.dart';
import 'package:ar_war/features/game/engine/visual_gyro.dart';
import 'package:ar_war/features/game/services/device_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

typedef _Job = ({int id, TransferableTypedData pixels, int w, int h, double zoom, List<NewMark> add, List<int> remove});
typedef _Step = ({int id, Float64List? step});
typedef _Walls = ({int id, List<TrackedMark> marks, List<int> owned, int seen, int known, double ms});

class _Mark {
  _Mark(this.id);
  final int id;
  bool owned = false;
  int tried = 0;
}

/// Relie le jeu à ce que filme la caméra : gyroscope visuel et impacts posés sur le vrai mur.
///
/// La mesure du mouvement et le suivi des murs tournent sur un autre cœur : l'affichage n'attend jamais.
class VisualTracking {
  VisualTracking(this.engine, {this.onRig});
  final GameEngine engine;
  final fusion = OrientationFusion();

  /// Orientation du téléphone au moment où l'image [id] a été prise.
  final void Function(int id, CameraRig rig)? onRig;

  /// Vrai sur un téléphone sans gyroscope : l'orientation vient alors de l'image.
  bool replacesGyro = false;

  /// Accrocher les impacts aux vrais murs. Coupé quand le téléphone peine : ils s'effacent en 2 secondes de toute façon.
  bool walls = true;

  final _marks = <Effect, _Mark>{};
  final _gone = <int>[];
  int _nextMark = 1;

  /// Dernière image mesurée, et orientation du téléphone à cet instant.
  int _shownId = 0;
  CameraRig? _shownRig;

  SendPort? _worker;
  Isolate? _isolate;
  final _inbox = ReceivePort();
  bool _starting = false, _busy = false, _closed = false;
  int lastId = 0, _arrivedAt = 0;
  CameraRig? _sentRig;
  (int, CameraFrame, double, CameraRig)? _waiting;

  // Mesures écrites dans le journal, pour régler le jeu sur un vrai téléphone.
  int _frames = 0, _good = 0, _dropped = 0, _drawn = 0, _held = 0, _visible = 0, _offs = 0, _regained = 0;
  double _off = 0, _delay = .015, _build = 0, _raster = 0, _wallMs = 0;
  String _surfaces = '';
  final _since = Stopwatch();

  void onFrame(CameraFrame f, double zoom) {
    lastId++;
    if (_closed) return;
    if (_worker == null) {
      if (!_starting) unawaited(_start());
      return;
    }
    if (_busy) {
      // La plus récente remplace celle qui attendait.
      if (_waiting != null) _dropped++;
      _waiting = (lastId, f, zoom, engine.rig);
      return;
    }
    _send(lastId, f, zoom, engine.rig);
  }

  void _send(int id, CameraFrame f, double zoom, CameraRig rig) {
    _busy = true;
    _sentRig = rig;
    _arrivedAt = f.arrivedAt;
    final _Job job = (id: id, pixels: TransferableTypedData.fromList([f.small]), w: f.w, h: f.h, zoom: zoom, add: _newMarks(), remove: [..._gone]);
    _gone.clear();
    _worker!.send(job);
  }

  Future<void> _start() async {
    _starting = true;
    _inbox.listen((m) {
      if (m is SendPort) {
        _worker = m;
      } else if (_closed) {
        return;
      } else if (m is _Step) {
        _onStep(m);
      } else {
        _onWalls(m as _Walls);
      }
    });
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    final i = await Isolate.spawn(_work, _inbox.sendPort, debugName: 'suivi');
    _isolate = i;
    if (_closed) i.kill(priority: Isolate.immediate);
  }

  static void _work(SendPort out) {
    final jobs = ReceivePort(), gyro = VisualGyro(), map = SurfaceMap(), clock = Stopwatch();
    out.send(jobs.sendPort);
    jobs.listen((m) {
      final j = m as _Job;
      final step = gyro.pushSmall(j.pixels.materialize().asFloat32List(), j.w, j.h, zoom: j.zoom);
      // La rotation part tout de suite : elle place déjà les impacts à peu de chose près.
      final _Step first = (id: j.id, step: step);
      out.send(first);
      clock
        ..reset()
        ..start();
      final p = gyro.pyramid;
      final marks = p == null ? const <TrackedMark>[] : map.push(j.id, p, step, zoom: j.zoom, add: j.add, remove: j.remove);
      clock.stop();
      final _Walls walls = (id: j.id, marks: marks, owned: map.owned.toList(), seen: map.surfaces.where((s) => s.locked).length, known: map.surfaces.length, ms: clock.elapsedMicroseconds / 1000);
      out.send(walls);
    });
  }

  void _onStep(_Step d) {
    // Retard réel de la mesure sur l'image affichée, écarté s'il est absurde (horloges différentes, pause).
    final late = (Timeline.now - _arrivedAt) / 1e6;
    final known = late > 0 && late < .12;
    if (known) _delay += (late - _delay) * .1;
    // L'image s'affiche sans attendre sa mesure : l'orientation à l'écran anticipe un peu.
    if (replacesGyro) fusion.visual(d.step, at: known ? _arrivedAt / 1e6 : null);
    final rig = replacesGyro ? fusion.measured.withFocal(engine.rig.focal) : _sentRig ?? engine.rig;
    _shownId = d.id;
    _shownRig = rig;
    onRig?.call(d.id, rig);
    if (d.step != null) _good++;
  }

  /// Impacts à rattacher à un mur : les nouveaux, et de temps en temps un de ceux qui n'ont rien trouvé.
  List<NewMark> _newMarks() {
    if (_marks.isNotEmpty) {
      final alive = Set.of(engine.effects);
      _marks.removeWhere((e, m) {
        final gone = !alive.contains(e);
        if (gone) _gone.add(m.id);
        return gone;
      });
    }
    final rig = _shownRig, out = <NewMark>[];
    if (rig == null || !walls) return out;
    var retried = false;
    for (final e in engine.effects) {
      if (e.kind != EffectKind.hole && e.kind != EffectKind.scorch) continue;
      var m = _marks[e];
      if (m != null) {
        if (m.owned || retried || _frames - m.tried < 6) continue;
        retried = true;
      }
      m ??= _marks[e] = _Mark(_nextMark++);
      m.tried = _frames;
      out.add((id: m.id, frame: _shownId, at: _toCamera(rig, e.pos), up: _toCamera(rig, V3.up), floor: e.floor));
    }
    return out;
  }

  static V3 _toCamera(CameraRig r, V3 p) => V3(p.dot(r.right), -p.dot(r.up), p.dot(r.forward));
  static V3 _toWorld(CameraRig r, V3 p) => r.right * p.x - r.up * p.y + r.forward * p.z;

  void _onWalls(_Walls d) {
    _busy = false;
    final rig = _shownRig!, effects = {for (final e in _marks.entries) e.value.id: e.key}, owned = d.owned.toSet();
    for (final e in _marks.entries) {
      // Une fois rattaché, on ne recommence pas, même si son mur a été oublié.
      if (owned.contains(e.value.id)) e.value.owned = e.key.anchored = true;
    }
    final walls = <int, List<(Effect, V3, V3)>>{}, held = <int, int>{};
    for (final m in d.marks) {
      final e = effects[m.id];
      held[m.surface] = m.held;
      if (e != null) (walls[m.surface] ??= []).add((e, _toWorld(rig, m.at), _toWorld(rig, m.normal)));
    }
    for (final MapEntry(key: surface, value: wall) in walls.entries) {
      final k = SurfaceMap.trust(wall.map((w) => (w.$1.pos, w.$2)), held: held[surface]!);
      if (held[surface] == 0) _regained++;
      for (final (e, at, normal) in wall) {
        e.pos = V3.lerp(e.pos, at, k);
        final off = e.pos.angleTo(at);
        _off += off * off;
        _offs++;
        final n = V3(normal.x, normal.y, 0);
        if (!e.floor && n.length > .5) e.facing = V3.lerp(e.facing, n.normalized, .15).normalized;
      }
    }
    // À l'écran : combien d'impacts sont tenus par leur mur ?
    final tracked = {for (final m in d.marks) m.id};
    for (final e in _marks.entries) {
      final p = rig.project(e.key.pos);
      if (p == null || p.pos.dy.abs() > .5 || p.pos.dx.abs() > .9) continue;
      _visible++;
      if (tracked.contains(e.value.id)) _held++;
    }
    _wallMs += d.ms;
    _surfaces = '${d.seen}/${d.known}';
    final next = _waiting;
    _waiting = null;
    if (next != null) _send(next.$1, next.$2, next.$3, next.$4);
    _since.start();
    if (++_frames % 150 == 0) _report();
  }

  void _onTimings(List<FrameTiming> t) {
    for (final f in t) {
      _drawn++;
      _build += f.buildDuration.inMicroseconds / 1000;
      _raster += f.rasterDuration.inMicroseconds / 1000;
    }
  }

  void _report() {
    final s = _since.elapsedMicroseconds / 1e6, n = _drawn == 0 ? 1 : _drawn;
    debugPrint('Suivi : ${(150 / s).toStringAsFixed(0)} images/s ($_dropped sautées), $_good/150 mesurées, retard ${(_delay * 1000).toStringAsFixed(0)} ms, murs $_surfaces en ${(_wallMs / 150).toStringAsFixed(1)} ms, '
        'impacts à l\'écran tenus ${_visible == 0 ? '-' : '${(_held * 100 / _visible).round()} %'} (${_marks.values.where((m) => m.owned).length}/${_marks.length} rattachés, écart ${_offs == 0 ? '-' : (math.sqrt(_off / _offs) * .77 * 2340).toStringAsFixed(1)} px, $_regained reprises), affichage ${(_drawn / s).toStringAsFixed(0)} i/s (calcul ${(_build / n).toStringAsFixed(1)} ms, dessin ${(_raster / n).toStringAsFixed(1)} ms), '
        '${replacesGyro ? 'sans' : 'avec'} gyroscope');
    _good = _dropped = _drawn = _held = _visible = _offs = _regained = 0;
    _build = _raster = _wallMs = _off = 0;
    _since.reset();
  }

  void dispose() {
    _closed = true;
    if (_starting) SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _isolate?.kill(priority: Isolate.immediate);
    _inbox.close();
  }
}
