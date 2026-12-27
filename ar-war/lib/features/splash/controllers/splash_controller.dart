import 'dart:async';

import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:get/get.dart';

/// Prépare les sons, puis ouvre les consignes de sécurité (première ouverture) ou le menu.
class SplashController extends GetxController {
  @override
  void onReady() {
    super.onReady();
    _route();
  }

  Future<void> _route() async {
    final repo = ProfileRepository.instance;
    SoundBoard.instance.volume = repo.volume.value;
    unawaited(SoundBoard.instance.load());
    await Future<void>.delayed(const Duration(milliseconds: 700));
    Get.offAllNamed<void>(repo.safetyDone ? AppRoutes.lobby : AppRoutes.safety);
  }
}
