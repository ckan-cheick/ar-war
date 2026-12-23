/// Clés du stockage local (GetStorage). Une seule source : jamais de chaîne écrite à la main ailleurs.
class StorageKeys {
  StorageKeys._();

  static const String onboardingDone = 'onboarding_done';
  static const String themeChoice = 'theme_choice';
  static const String hapticsEnabled = 'haptics_enabled';
  static const String session = 'session';
}

/// Clés propres au jeu.
abstract final class GameKeys {
  static const profile = 'game_profile';
  static const volume = 'game_volume';
  static const aimAssist = 'game_aim_assist';
  static const sharpCamera = 'game_sharp_camera';
  static const safetyDone = 'game_safety_done';
}
