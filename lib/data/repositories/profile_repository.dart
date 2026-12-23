import 'package:ar_war/data/models/player_profile.dart';
import 'package:ar_war/utils/constants/storage_keys.dart';
import 'package:ar_war/utils/local_storage/storage_utility.dart';
import 'package:get/get.dart';

/// Seul point d'accès au profil et aux réglages de jeu enregistrés sur le téléphone.
class ProfileRepository extends GetxService {
  static ProfileRepository get instance => Get.find();
  final _storage = AppLocalStorage();

  final profile = PlayerProfile().obs;
  final volume = 1.0.obs;
  final aimAssist = true.obs;
  final sharpCamera = false.obs;

  @override
  void onInit() {
    super.onInit();
    final saved = _storage.readData<Map<dynamic, dynamic>>(GameKeys.profile);
    if (saved != null) profile.value = PlayerProfile.fromJson(saved);
    volume.value = _storage.readData<num>(GameKeys.volume)?.toDouble() ?? 1;
    aimAssist.value = _storage.readData<bool>(GameKeys.aimAssist) ?? true;
    sharpCamera.value = _storage.readData<bool>(GameKeys.sharpCamera) ?? false;
  }

  bool get safetyDone => _storage.readData<bool>(GameKeys.safetyDone) ?? false;
  void markSafetyDone() => _storage.saveData(GameKeys.safetyDone, true);

  void edit(void Function(PlayerProfile p) change) {
    change(profile.value);
    profile.refresh();
    _storage.saveData(GameKeys.profile, profile.value.toJson());
  }

  void setVolume(double v) {
    volume.value = v;
    _storage.saveData(GameKeys.volume, v);
  }

  void setAimAssist(bool v) {
    aimAssist.value = v;
    _storage.saveData(GameKeys.aimAssist, v);
  }

  void setSharpCamera(bool v) {
    sharpCamera.value = v;
    _storage.saveData(GameKeys.sharpCamera, v);
  }
}
