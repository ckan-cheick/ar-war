import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/storage_keys.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:ar_war/utils/local_storage/storage_utility.dart';
import 'package:get/get.dart';

class OnboardingController extends GetxController {
  Future<void> finish() async {
    Haptics.light();
    await AppLocalStorage().saveData(StorageKeys.onboardingDone, true);
    Get.offAllNamed(AppRoutes.login);
  }
}
