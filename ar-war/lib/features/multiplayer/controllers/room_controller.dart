import 'dart:async';

import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/features/multiplayer/net/room_code.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:get/get.dart';

/// Salon d'attente : règles, équipes, tenues, lancement.
class RoomController extends GetxController {
  RoomController(this.session);
  final NetSession session;
  final code = RxnString();
  final revision = 0.obs;
  final lost = RxnString();
  bool _moved = false;
  int _known = 0;

  @override
  void onInit() {
    super.onInit();
    session.addListener(_changed);
    if (session.isHost) unawaited(_loadCode());
  }

  @override
  void onReady() {
    super.onReady();
    if (session.isHost && session.phase == NetPhase.ended) session.backToLobby();
    _changed();
  }

  Future<void> _loadCode() async {
    for (final ip in await NetSession.localAddresses()) {
      final c = RoomCode.encode(ip);
      if (c != null) {
        code.value = c;
        return;
      }
    }
  }

  void _changed() {
    if (_moved) return;
    if (session.phase == NetPhase.playing) {
      _moved = true;
      // L'écran de scan est peut-être ouvert par-dessus : on remplace toute la pile.
      Get.offAllNamed<void>(AppRoutes.game, arguments: MatchSetup(mode: GameMode.duel, weapon: ProfileRepository.instance.profile.value.weapon, session: session));
      return;
    }
    if (session.phase == NetPhase.closed) lost.value = session.error ?? 'Partie fermée';
    if (session.players.length > _known && _known > 0) {
      SoundBoard.instance.play(Sfx.tick);
      Haptics.light();
    }
    _known = session.players.length;
    revision.value++;
  }

  void leave() {
    if (_moved) return;
    _moved = true;
    unawaited(session.close());
    Get.offAllNamed<void>(AppRoutes.lobby);
  }

  @override
  void onClose() {
    session.removeListener(_changed);
    super.onClose();
  }
}
