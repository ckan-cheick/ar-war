import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:math' as math;

import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/services/body_camera.dart';
import 'package:ar_war/features/game/services/device_bridge.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/features/game/services/sprite_store.dart';
import 'package:ar_war/features/game/services/visual_tracking.dart';
import 'package:ar_war/features/game/widgets/world_painter.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class FeedLine {
  FeedLine(this.killer, this.victim, {required this.head, required this.mine, required this.at});
  final String killer, victim;
  final bool head, mine;
  final double at;
}

/// Relie le moteur au monde réel : caméra, capteurs, sons, vibrations et réseau.
class GameController extends GetxController with WidgetsBindingObserver {
  GameController(this.setup);
  final MatchSetup setup;

  late final GameEngine engine;
  late final VisualTracking tracking;
  final camera = BodyCamera();
  final sprites = SpriteStore();
  final sound = SoundBoard.instance;

  /// Avance à chaque image : redessine le monde et l'arme.
  final frame = ValueNotifier(0);

  /// Avance seulement quand une valeur affichée change : redessine l'interface.
  final hud = ValueNotifier(0);

  /// Fluidité réelle, mise à jour chaque seconde : images à l'écran, images de la caméra, calcul et dessin (ms).
  final perf = ValueNotifier('');
  int _drawn = 0, _filmed = 0;
  double _build = 0, _raster = 0;
  final _second = Stopwatch()..start();

  /// Chaleur du téléphone (0 à 6) et mode économe : moins d'analyses et de particules, affichage toujours fluide.
  int _heat = 0, _slow = 0;
  bool _calm = false;
  final loading = 0.0.obs;
  final ready = false.obs;
  final loadError = RxnString();
  final countdown = RxnInt();
  final menuOpen = false.obs;
  final feed = <FeedLine>[];

  double aspect = 2, viewZoom = 1;
  double _dragYaw = 0, _dragPitch = 0;
  MotionSample? _motion;
  bool get hasSensors => _motion != null;
  StreamSubscription<MotionSample>? _motionSub;
  StreamSubscription<NetEvent>? _netSub;
  CameraRig? _smooth;
  CameraRig _shotRig = CameraRig.level;
  CameraRig? _imageRig;
  double _shotZoom = 1, _shotTime = 0, _bodyDelay = 0;
  int _seconds = 0;
  int _shotId = -1;
  int _hudHash = 0;
  double _heartIn = 0, _reportIn = 0, _reported = GameEngine.maxHp;
  String? _lastAttacker, killedBy;
  bool _lastHead = false, _left = false, _started = false;

  NetSession? get session => setup.session;
  SceneLight get light => camera.state.value == CameraState.live ? SceneLight(camera.light, camera.tintR, camera.tintB) : const SceneLight(.5, 1.02, .97);

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance
      ..addObserver(this)
      ..addTimingsCallback(_onTimings);
    final repo = ProfileRepository.instance;
    engine = GameEngine(mode: setup.mode, primary: setup.weapon, duration: setup.mode == GameMode.training ? 180 : 0, aimAssist: repo.aimAssist.value ? .016 : .004);
    tracking = VisualTracking(engine, onRig: _onRig);
    engine.surfaceColor = (p) => camera.colorAt(p, aspect, viewZoom);
    sound.volume = repo.volume.value;
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    unawaited(DeviceBridge.keepAwake(true));
    unawaited(sound.music(false));
    _motionSub = DeviceBridge.motion().listen(_onMotion, onError: (Object e) => debugPrint('Capteurs : $e'));
    unawaited(DeviceBridge.hasGyroscope().then((yes) => tracking.replacesGyro = !yes));
    camera
      ..onFrame = _onFrame
      ..onCapture = _onCapture
      ..onBody = _onBody
      ..state.addListener(_onCamera);
    session?.addListener(_onSession);
    _netSub = session?.events.listen(_onNet);
    try {
      final sounds = sound.load();
      final cam = camera.start(detectPeople: setup.mode != GameMode.survival, farPeople: true, sharp: ProfileRepository.instance.sharpCamera.value);
      await sprites.load([for (final w in engine.weapons) w.id], withDrones: setup.mode == GameMode.survival, progress: (p) => loading.value = p);
      // Ni le son ni la caméra ne doivent bloquer l'entrée en jeu.
      await Future.wait([sounds, cam]).timeout(const Duration(seconds: 12), onTimeout: () => const []);
    } catch (e, s) {
      debugPrint('Chargement : $e\n$s');
      if (!_left) loadError.value = 'Chargement impossible. Relance la partie.';
      return;
    }
    if (_left) return;
    ready.value = true;
    for (var i = 3; i > 0; i--) {
      countdown.value = i;
      sound.play(Sfx.tick, gain: .7);
      DeviceBridge.vibrate(18, 80);
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (_left) return;
    }
    countdown.value = 0;
    sound.play(Sfx.go);
    DeviceBridge.vibrate(60, 180);
    _started = true;
    if (setup.mode == GameMode.training) engine.say('VISE UNE PERSONNE', 4);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!_left) countdown.value = null;
  }

  void _onCamera() {
    if (camera.state.value == CameraState.unavailable || camera.state.value == CameraState.denied) {
      unawaited(sprites.loadRoom().then((_) => frame.value++, onError: (Object _) {}));
    }
    hud.value++;
  }

  // ── Une image ────────────────────────────────────────────────────────────

  void tick(double dt) {
    if (!ready.value || _left) return;
    _updateCamera(dt);
    if (_started) {
      engine.tick(dt);
      for (final e in engine.drain()) {
        _onEvent(e);
      }
      _ambient(dt);
      _reportHealth(dt);
    }
    frame.value++;
    final h = Object.hash(Object.hash(engine.hp.ceil(), engine.armor.ceil(), engine.piercing), engine.ammo.mag, engine.ammo.spare, engine.ammo.id, engine.grenades, engine.reload != null, engine.aiming, engine.notice,
        engine.floater?.value, engine.time.floor(), engine.wave, engine.score, engine.alive ? 0 : engine.respawnIn?.ceil(), engine.locked, engine.bodyHp, feed.length);
    if (h != _hudHash) {
      _hudHash = h;
      hud.value++;
    }
  }

  void _onTimings(List<FrameTiming> t) {
    for (final f in t) {
      _drawn++;
      _build += f.buildDuration.inMicroseconds / 1000;
      _raster += f.rasterDuration.inMicroseconds / 1000;
    }
    final s = _second.elapsedMicroseconds / 1e6;
    if (s < 1 || _left) return;
    final fps = _drawn / s;
    unawaited(DeviceBridge.heat().then((h) => _heat = h));
    // Trois secondes lentes de suite, ou un téléphone qu'Android ralentit déjà : on allège jusqu'à la fin de la partie.
    _slow = _started && fps < 45 ? _slow + 1 : 0;
    if (!_calm && (_slow >= 3 || _heat >= 2)) {
      _calm = camera.calm = engine.light = true;
      tracking.walls = false;
    }
    perf.value = 'v${AppTexts.version}  ${fps.round()} i/s  caméra ${(_filmed / s).round()}  calcul ${(_build / _drawn).round()} ms  dessin ${(_raster / _drawn).round()} ms  chaleur $_heat${_calm ? '  éco' : ''}';
    debugPrint('Mesure : ${perf.value}');
    if (setup.mode != GameMode.survival && ++_seconds % 5 == 0) {
      debugPrint('Cible : ${camera.found}/${camera.analysed} analyses avec quelqu\'un (${camera.foundCloser} de près), retard ${(_bodyDelay * 1000).round()} ms, '
          '${engine.hits} touches sur ${engine.shots} tirs, dont ${engine.lateHits} rattrapées');
    }
    _drawn = _filmed = 0;
    _build = _raster = 0;
    _second.reset();
  }

  void _onMotion(MotionSample m) {
    _motion = m;
    if (tracking.replacesGyro) tracking.fusion.sensor(CameraRig.fromQuaternion(m.qx, m.qy, m.qz, m.qw, m.turn));
  }

  void _onFrame(CameraFrame f) {
    _filmed++;
    if (!_left && ready.value) tracking.onFrame(f, camera.zoom);
  }

  void _onRig(int id, CameraRig rig) {
    _imageRig = rig;
    // La détection de personne porte sur cette même image : on lui donne l'orientation exacte.
    if (id == _shotId) _shotRig = rig;
  }

  void _updateCamera(double dt) {
    final m = _motion;
    final visual = m != null && tracking.replacesGyro && camera.state.value == CameraState.live;
    if (visual) tracking.fusion.tick(dt, now: Timeline.now / 1e6);
    var rig = visual ? tracking.fusion.rig : m == null ? CameraRig.level : CameraRig.fromQuaternion(m.qx, m.qy, m.qz, m.qw, m.turn);
    if (m != null) engine.moving += (((m.movement - .6) / 3.2).clamp(0.0, 1.0) - engine.moving) * math.min(1, dt * 5);
    rig = rig.turned(_dragYaw, _dragPitch);

    // Zoom : la lunette utilise le vrai zoom de la caméra, les autres armes un léger grossissement de l'image.
    final spec = engine.spec, a = Curves.easeInOut.transform(engine.aim);
    final wanted = spec.scoped && a > .6 ? spec.aimZoom : 1.0;
    final optical = camera.setZoom(wanted);
    final rest = spec.scoped ? (a > .6 ? spec.aimZoom / optical : 1 + .12 * a) : 1 + (spec.aimZoom - 1) * a;
    viewZoom += (rest - viewZoom) * math.min(1, dt * 14);

    // Champ horizontal d'environ 66° pour une caméra principale de téléphone filmant en 16/9.
    final focal = .77 * math.max(aspect, 16 / 9) * viewZoom * optical;
    rig = rig.withFocal(focal);
    // Léger lissage : absorbe le tremblement des mains et colle au retard de l'image caméra.
    // Quand l'orientation vient de l'image elle-même, elle est déjà exactement en phase : ne rien ajouter.
    final s = _smooth;
    _smooth = s == null || m == null || (visual && tracking.fusion.tracking) ? rig : CameraRig.blend(s, rig, 1 - math.pow(.0000002, dt).toDouble());
    engine.updateCamera(_smooth!, dt);
  }

  /// L'analyse prend quelques dizaines de millisecondes : on garde l'orientation du moment de la prise de vue.
  void _onCapture() {
    _shotRig = _imageRig ?? engine.rig;
    _shotId = tracking.lastId;
    _shotZoom = viewZoom;
    _shotTime = engine.time - (camera.capturedAt == 0 ? 0 : ((Timeline.now - camera.capturedAt) / 1e6).clamp(0.0, .3));
  }

  void _onBody(BodyFrame? f) {
    if (f == null || _left) return;
    _bodyDelay += (engine.time - _shotTime - _bodyDelay) * .1;
    engine.body = BodyTarget.fromScreen(f.toScreen(aspect, _shotZoom), _shotRig, _shotTime, signature: f.signature);
  }

  /// Regarder au doigt : complète les capteurs, et les remplace sur un appareil qui n'en a pas.
  void drag(Offset d, double height) {
    // Avec la vraie caméra et le gyroscope, on vise en bougeant le téléphone : le décor virtuel reste collé au réel.
    if (hasSensors && camera.state.value == CameraState.live) return;
    final k = 1 / (height * engine.rig.focal) * (hasSensors ? .8 : 1.6);
    _dragYaw += d.dx * k;
    _dragPitch = (_dragPitch - d.dy * k).clamp(-1.2, 1.2);
  }

  void _ambient(double dt) {
    if (engine.alive && engine.hp < 150) {
      _heartIn -= dt;
      if (_heartIn <= 0) {
        _heartIn = .55 + engine.hp / 300;
        sound.play(Sfx.heartbeat, gain: .8);
        DeviceBridge.vibrate(25, 70);
      }
    }
    if (setup.mode == GameMode.survival && frame.value % 12 == 0) {
      final live = engine.drones.where((d) => d.alive);
      if (live.isEmpty || engine.over || engine.paused) {
        sound.rotor(0, 0);
      } else {
        final d = live.reduce((a, b) => a.distance < b.distance ? a : b);
        sound.rotor((1.6 / math.max(1.4, d.distance)).clamp(.05, .75), d.pos.normalized.dot(engine.rig.right));
      }
    }
  }

  // ── Événements du jeu ────────────────────────────────────────────────────

  void _onEvent(GameEvent e) {
    switch (e.type) {
      case GameEventType.shot:
        switch (e.weapon!) {
          case WeaponId.pistol:
            sound.playOneOf(const [Sfx.pistol0, Sfx.pistol1, Sfx.pistol2], gain: .85);
            DeviceBridge.vibrate(28, 170);
          case WeaponId.rifle:
            sound.playOneOf(const [Sfx.rifle0, Sfx.rifle1, Sfx.rifle2], gain: .9);
            DeviceBridge.vibrate(24, 200);
          case WeaponId.sniper:
            sound.play(Sfx.sniper0);
            DeviceBridge.vibrate(90, 255);
        }
      case GameEventType.impact:
        // Le son du mur arrive un peu après la détonation, plus faible de loin.
        final gain = (2.6 / math.max(3, e.amount)).clamp(.25, .8);
        unawaited(Future<void>.delayed(const Duration(milliseconds: 45), () => _left ? null : sound.playOneOf(const [Sfx.impact0, Sfx.impact1, Sfx.impact2], gain: gain, pan: e.pan)));
      case GameEventType.shell:
        unawaited(Future<void>.delayed(const Duration(milliseconds: 520), () => _left ? null : sound.play(Sfx.shell, gain: .35, pan: .4)));
      case GameEventType.dry:
        sound.play(Sfx.dry);
        DeviceBridge.vibrate(10, 60);
      case GameEventType.magOut:
        sound.play(Sfx.magOut, gain: .8);
      case GameEventType.magIn:
        sound.play(Sfx.magIn, gain: .9);
        DeviceBridge.vibrate(18, 110);
      case GameEventType.slide || GameEventType.weaponSwap:
        sound.play(Sfx.slide, gain: .8);
      case GameEventType.bolt:
        unawaited(Future<void>.delayed(const Duration(milliseconds: 220), () => sound.play(Sfx.bolt, gain: .8)));
      case GameEventType.hit:
        sound.play(Sfx.hit, gain: .75);
      case GameEventType.headshot:
        sound.play(Sfx.headshot, gain: .85);
      case GameEventType.kill:
        sound.play(Sfx.kill, gain: .9);
        DeviceBridge.vibrate(70, 200);
      case GameEventType.hurt:
        sound.play(Sfx.hurt, gain: .9, pan: e.pan);
        DeviceBridge.vibrate((40 + e.amount).round().clamp(40, 200), 255);
      case GameEventType.nearMiss:
        sound.play(Sfx.whizz, gain: .6, pan: e.pan);
      case GameEventType.died:
        DeviceBridge.vibrate(500, 255);
        killedBy = session?.players[_lastAttacker]?.name;
        session?.reportDeath(_lastAttacker, head: _lastHead);
      case GameEventType.respawned:
        _lastAttacker = killedBy = null;
        _reported = -1;
        sound.play(Sfx.go, gain: .6);
      case GameEventType.droneCharge:
        sound.play(Sfx.tick, gain: .35, pan: e.pan);
      case GameEventType.droneShot:
        sound.play(Sfx.droneFire, gain: (3.2 / math.max(3, e.amount)).clamp(.3, .9), pan: e.pan);
      case GameEventType.droneDown:
        sound.play(Sfx.droneDown, gain: .9, pan: e.pan);
      case GameEventType.explosion:
        sound.play(Sfx.explosion, gain: (4 / math.max(3.5, e.amount)).clamp(.35, 1), pan: e.pan);
        DeviceBridge.vibrate(220, 255);
      case GameEventType.pin:
        sound.play(Sfx.pin);
      case GameEventType.pickup:
        sound.play(Sfx.pickup);
        Haptics.success();
      case GameEventType.waveClear:
        sound.play(Sfx.levelup, gain: .8);
      case GameEventType.outgoingHit:
        final s = session, target = s?.resolveTarget(e.signature);
        if (target != null) s!.sendHit(target.id, e.amount, head: e.zone == HitZone.head);
      case GameEventType.waveStart || GameEventType.notice:
        break;
      case GameEventType.ended:
        unawaited(_finish());
    }
  }

  // ── Réseau ───────────────────────────────────────────────────────────────

  void _onNet(NetEvent e) {
    switch (e) {
      case NetHit():
        if (!_started || !engine.alive) return;
        _lastAttacker = e.from.id;
        _lastHead = e.head;
        engine.hurt(e.damage, killer: e.from.name);
      case NetKill():
        final s = session!;
        feed.add(FeedLine(e.killer?.name ?? '?', e.victim.name, head: e.head, mine: e.killer?.id == s.myId, at: engine.time));
        if (feed.length > 4) feed.removeAt(0);
        if (e.killer?.id == s.myId) engine.confirmKill(e.victim.name, headshot: e.head);
        hud.value++;
    }
  }

  void _onSession() {
    final s = session!;
    if (s.phase == NetPhase.ended || s.phase == NetPhase.closed) {
      engine.finish();
      if (!_started) unawaited(_finish());
    }
    hud.value++;
  }

  void _reportHealth(double dt) {
    final s = session;
    if (s == null) return;
    _reportIn -= dt;
    if (_reportIn > 0 || (engine.hp - _reported).abs() < 1 || !engine.alive) return;
    _reportIn = .25;
    _reported = engine.hp;
    s.reportHealth(engine.hp, alive: true);
  }

  /// Adversaire actuellement dans le viseur (nom et santé).
  NetPlayer? get aimedPlayer => session == null || !engine.locked ? null : session!.resolveTarget(engine.body?.signature);

  // ── Fin ──────────────────────────────────────────────────────────────────

  /// Ouvre ou ferme le menu. Le temps ne s'arrête qu'en solo : une partie à plusieurs continue.
  void showMenu(bool open) {
    if (engine.over) return;
    menuOpen.value = open;
    engine.setTrigger(false);
    if (session == null) {
      engine.paused = open;
      if (open) sound.rotor(0, 0);
    }
    hud.value++;
  }

  void quit() {
    if (_left) return;
    _left = true;
    unawaited(session?.close());
    Get.offAllNamed<void>(AppRoutes.lobby);
  }

  Future<void> _finish() async {
    if (_left) return;
    menuOpen.value = false;
    sound.rotor(0, 0);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (_left) return;
    _left = true;
    final s = session, repo = ProfileRepository.instance;
    final won = switch (setup.mode) { GameMode.duel => s!.won, GameMode.training => engine.kills > 0, GameMode.survival => engine.wave > repo.profile.value.bestWave };
    final before = repo.profile.value.xp, gained = MatchResult.xpFor(engine, won: won);
    final record = setup.mode == GameMode.survival && engine.score > repo.profile.value.bestScore;
    repo.edit((p) {
      p
        ..xp += gained
        ..kills += engine.kills
        ..headshots += engine.headshots
        ..matches += 1;
      if (setup.mode == GameMode.duel && won) p.wins++;
      if (setup.mode == GameMode.survival) {
        p
          ..bestWave = math.max(p.bestWave, engine.wave)
          ..bestScore = math.max(p.bestScore, engine.score);
      }
    });
    Get.offNamed<void>(AppRoutes.result,
        arguments: MatchResult(mode: setup.mode, weapon: setup.weapon, won: won, record: record, score: engine.score, kills: engine.kills, deaths: engine.deaths, headshots: engine.headshots,
            accuracy: engine.accuracy, wave: engine.wave, seconds: engine.time, xpBefore: before, xpGained: gained, ranking: s?.ranking ?? const [], session: s?.phase == NetPhase.closed ? null : s));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Appel reçu, écran verrouillé : la partie solo se met en pause d'elle-même.
    if (state != AppLifecycleState.resumed && _started && !engine.over && session == null) showMenu(true);
  }

  @override
  void onClose() {
    _left = true;
    WidgetsBinding.instance
      ..removeObserver(this)
      ..removeTimingsCallback(_onTimings);
    tracking.dispose();
    unawaited(_motionSub?.cancel());
    unawaited(_netSub?.cancel());
    session?.removeListener(_onSession);
    camera.state.removeListener(_onCamera);
    unawaited(camera.dispose());
    unawaited(DeviceBridge.keepAwake(false));
    sound.rotor(0, 0);
    // Les images peuvent encore servir à la dernière image affichée : on libère juste après.
    WidgetsBinding.instance.addPostFrameCallback((_) => sprites.dispose());
    super.onClose();
  }
}
