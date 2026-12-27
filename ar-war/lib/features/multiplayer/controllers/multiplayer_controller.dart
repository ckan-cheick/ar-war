import 'dart:async';
import 'dart:io';

import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/services/device_bridge.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/features/multiplayer/net/room_code.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// Créer une partie, ou en trouver une sur le même Wi-Fi.
class MultiplayerController extends GetxController {
  final repo = ProfileRepository.instance;
  late final name = TextEditingController(text: repo.profile.value.name);
  final code = TextEditingController();
  final finder = RoomFinder();
  final busy = false.obs;
  final error = RxnString();

  @override
  void onInit() {
    super.onInit();
    unawaited(DeviceBridge.multicast(true));
    unawaited(finder.start());
  }

  String _saveName() {
    final n = name.text.trim();
    if (n.isNotEmpty && n != repo.profile.value.name) repo.edit((p) => p.name = n.length > 14 ? n.substring(0, 14) : n);
    return repo.profile.value.name;
  }

  Future<void> _open(Future<NetSession> Function() make, String failed) async {
    if (busy.value) return;
    busy.value = true;
    error.value = null;
    Haptics.light();
    try {
      final s = await make();
      if (isClosed) {
        await s.close();
        return;
      }
      if (s.phase == NetPhase.closed) {
        error.value = s.error ?? failed;
        return;
      }
      Get.offNamed<void>(AppRoutes.room, arguments: s);
    } catch (e) {
      debugPrint('Multijoueur : $e');
      error.value = failed;
      Haptics.error();
    } finally {
      busy.value = false;
    }
  }

  Future<void> create() async {
    if ((await NetSession.localAddresses()).isEmpty) {
      error.value = GameTexts.noWifi;
      return;
    }
    await _open(() => NetSession.host(_saveName()), GameTexts.hostFailed);
  }

  Future<void> joinRoom(FoundRoom r) => _open(() => NetSession.join(r.address, _saveName(), port: r.port), GameTexts.joinFailed);

  Future<void> joinCode() async {
    final ip = RoomCode.decode(code.text);
    if (ip == null) {
      error.value = GameTexts.codeWrong;
      return;
    }
    await _open(() => NetSession.join(InternetAddress(ip), _saveName()), GameTexts.joinFailed);
  }

  @override
  void onClose() {
    finder.stop();
    unawaited(DeviceBridge.multicast(false));
    name.dispose();
    code.dispose();
    super.onClose();
  }
}
