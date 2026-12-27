import 'package:flutter/material.dart';
import 'package:ar_war/data/repositories/auth_repository.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:ar_war/utils/popups/loaders.dart';
import 'package:get/get.dart';

/// Connexion et inscription. L'état (champs, chargement) vit ici ; les écrans ne font que l'afficher.
class AuthController extends GetxController {
  final AuthRepository _repo = AuthRepository();

  final GlobalKey<FormState> loginKey = GlobalKey<FormState>();
  final GlobalKey<FormState> signupKey = GlobalKey<FormState>();

  final TextEditingController loginEmail = TextEditingController();
  final TextEditingController loginPassword = TextEditingController();
  final TextEditingController signupName = TextEditingController();
  final TextEditingController signupEmail = TextEditingController();
  final TextEditingController signupPassword = TextEditingController();

  final RxBool busy = false.obs;

  Future<void> login() async {
    if (busy.value) return;
    if (!(loginKey.currentState?.validate() ?? false)) {
      Haptics.error();
      return;
    }
    await _run(
      () => _repo.login(email: loginEmail.text.trim(), password: loginPassword.text),
      failureTitle: AppTexts.loginFailed,
    );
  }

  Future<void> signup() async {
    if (busy.value) return;
    if (!(signupKey.currentState?.validate() ?? false)) {
      Haptics.error();
      return;
    }
    await _run(
      () => _repo.signup(name: signupName.text.trim(), email: signupEmail.text.trim(), password: signupPassword.text),
      failureTitle: AppTexts.loginFailed,
    );
  }

  void goToSignup() => Get.toNamed(AppRoutes.signup);

  Future<void> _run(Future<Object?> Function() action, {required String failureTitle}) async {
    busy.value = true;
    try {
      await action();
      Haptics.success();
      Get.offAllNamed(AppRoutes.home);
    } catch (e) {
      AppLoaders.errorSnackBar(title: failureTitle, message: e.toString().replaceFirst('Exception: ', ''));
    } finally {
      busy.value = false;
    }
  }

  @override
  void onClose() {
    for (final c in [loginEmail, loginPassword, signupName, signupEmail, signupPassword]) {
      c.dispose();
    }
    super.onClose();
  }
}
