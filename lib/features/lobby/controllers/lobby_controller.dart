import 'dart:async';

import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class LobbyController extends GetxController with WidgetsBindingObserver {
  final repo = ProfileRepository.instance;

  @override
  void onReady() {
    super.onReady();
    WidgetsBinding.instance.addObserver(this);
    unawaited(SoundBoard.instance.music(true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) unawaited(SoundBoard.instance.music(false));
    if (state == AppLifecycleState.resumed && Get.currentRoute == AppRoutes.lobby) unawaited(SoundBoard.instance.music(true));
  }

  void play(GameMode mode) {
    Haptics.light();
    SoundBoard.instance.play(Sfx.slide, gain: .6);
    if (mode == GameMode.duel) {
      Get.toNamed<void>(AppRoutes.multiplayer);
    } else {
      Get.offNamed<void>(AppRoutes.game, arguments: MatchSetup(mode: mode, weapon: repo.profile.value.weapon));
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(SoundBoard.instance.music(false));
    super.onClose();
  }
}
