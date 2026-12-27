import 'dart:async';

import 'package:ar_war/features/game/engine/clothes_signature.dart';
import 'package:ar_war/features/game/services/body_camera.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:get/get.dart';

/// Mémorise la couleur des vêtements de chaque joueur : moyenne de plusieurs images.
class ScanController extends GetxController {
  ScanController(this.session);
  final NetSession session;
  static const needed = 14;

  final camera = BodyCamera();
  final target = RxnString();
  final progress = 0.0.obs;
  final revision = 0.obs;
  final _samples = <List<double>>[];

  List<NetPlayer> get others => session.players.values.where((p) => p.id != session.myId).toList();

  @override
  void onInit() {
    super.onInit();
    target.value = others.where((p) => p.signature == null).firstOrNull?.id ?? others.firstOrNull?.id;
    session.addListener(_changed);
    camera.onBody = _onBody;
    unawaited(camera.start(detectPeople: true));
  }

  void _changed() => revision.value++;

  void pick(String id) {
    Haptics.select();
    target.value = id;
    _samples.clear();
    progress.value = 0;
  }

  void _onBody(BodyFrame? f) {
    final id = target.value, s = f?.signature;
    if (id == null || s == null || progress.value >= 1) return;
    _samples.add(s);
    progress.value = _samples.length / needed;
    if (_samples.length < needed) return;
    session.scanned(id, average(_samples));
    SoundBoard.instance.play(Sfx.pickup);
    Haptics.success();
    unawaited(_next(id));
  }

  static List<double> average(List<List<double>> samples) =>
      [for (var i = 0; i < ClothesSignature.length; i++) samples.fold<double>(0, (a, b) => a + b[i]) / samples.length];

  Future<void> _next(String done) async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (isClosed) return;
    final next = others.where((p) => p.id != done && p.signature == null).firstOrNull;
    if (next == null) {
      Get.back<void>();
    } else if (target.value == done) {
      pick(next.id);
    }
  }

  @override
  void onClose() {
    session.removeListener(_changed);
    unawaited(camera.dispose());
    super.onClose();
  }
}
