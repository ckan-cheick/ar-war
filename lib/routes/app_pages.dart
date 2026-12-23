import 'package:ar_war/features/arsenal/controllers/arsenal_controller.dart';
import 'package:ar_war/features/arsenal/screens/arsenal_screen.dart';
import 'package:ar_war/features/authentication/controllers/auth_controller.dart';
import 'package:ar_war/features/authentication/screens/login_screen.dart';
import 'package:ar_war/features/authentication/screens/signup_screen.dart';
import 'package:ar_war/features/game/controllers/game_controller.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/screens/game_screen.dart';
import 'package:ar_war/features/game/screens/result_screen.dart';
import 'package:ar_war/features/home/controllers/home_controller.dart';
import 'package:ar_war/features/home/screens/home_screen.dart';
import 'package:ar_war/features/lobby/controllers/lobby_controller.dart';
import 'package:ar_war/features/lobby/screens/lobby_screen.dart';
import 'package:ar_war/features/lobby/screens/safety_screen.dart';
import 'package:ar_war/features/multiplayer/controllers/multiplayer_controller.dart';
import 'package:ar_war/features/multiplayer/controllers/room_controller.dart';
import 'package:ar_war/features/multiplayer/controllers/scan_controller.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/features/multiplayer/screens/multiplayer_screen.dart';
import 'package:ar_war/features/multiplayer/screens/room_screen.dart';
import 'package:ar_war/features/multiplayer/screens/scan_screen.dart';
import 'package:ar_war/features/onboarding/controllers/onboarding_controller.dart';
import 'package:ar_war/features/onboarding/screens/onboarding_screen.dart';
import 'package:ar_war/features/settings/screens/game_settings_screen.dart';
import 'package:ar_war/features/splash/controllers/splash_controller.dart';
import 'package:ar_war/features/splash/screens/splash_screen.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:get/get.dart';

/// Table des routes : chaque écran est lié à son contrôleur ici (une ligne par écran).
/// Nouvelle fonctionnalité = un dossier dans `lib/features/` + une entrée ici + une constante dans `AppRoutes`.
class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashScreen(),
      binding: BindingsBuilder.put(() => SplashController()),
    ),
    GetPage(
      name: AppRoutes.onboarding,
      page: () => const OnboardingScreen(),
      binding: BindingsBuilder.put(() => OnboardingController()),
    ),
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginScreen(),
      binding: BindingsBuilder.put(() => AuthController()),
    ),
    GetPage(
      name: AppRoutes.signup,
      page: () => const SignupScreen(),
      binding: BindingsBuilder.put(() => AuthController()),
    ),
    GetPage(
      name: AppRoutes.home,
      page: () => const HomeScreen(),
      binding: BindingsBuilder.put(() => HomeController()),
    ),
    GetPage(name: AppRoutes.safety, page: () => const SafetyScreen()),
    GetPage(name: AppRoutes.lobby, page: () => const LobbyScreen(), binding: BindingsBuilder.put(() => LobbyController())),
    GetPage(name: AppRoutes.arsenal, page: () => const ArsenalScreen(), binding: BindingsBuilder.put(() => ArsenalController())),
    GetPage(name: AppRoutes.gameSettings, page: () => const GameSettingsScreen()),
    GetPage(name: AppRoutes.multiplayer, page: () => const MultiplayerScreen(), binding: BindingsBuilder.put(() => MultiplayerController())),
    GetPage(name: AppRoutes.room, page: () => const RoomScreen(), binding: BindingsBuilder.put(() => RoomController(Get.arguments as NetSession))),
    GetPage(name: AppRoutes.scan, page: () => const ScanScreen(), binding: BindingsBuilder.put(() => ScanController(Get.arguments as NetSession))),
    // Pas de geste retour ni de transition pendant la partie : un glissement du doigt ne doit pas la quitter.
    GetPage(name: AppRoutes.game, page: () => const GameScreen(), popGesture: false, transition: Transition.fadeIn, binding: BindingsBuilder.put(() => GameController(Get.arguments as MatchSetup))),
    GetPage(name: AppRoutes.result, page: () => ResultScreen(result: Get.arguments as MatchResult), popGesture: false, transition: Transition.fadeIn),
  ];
}
