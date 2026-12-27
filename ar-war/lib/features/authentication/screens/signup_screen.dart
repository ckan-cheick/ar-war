import 'package:flutter/material.dart';
import 'package:ar_war/common/widgets/adaptive_platform.dart';
import 'package:ar_war/common/widgets/forms.dart';
import 'package:ar_war/common/widgets/hook_text.dart';
import 'package:ar_war/common/widgets/responsive.dart';
import 'package:ar_war/features/authentication/controllers/auth_controller.dart';
import 'package:ar_war/features/authentication/widgets/submit_button.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:ar_war/utils/validators/validation.dart';
import 'package:get/get.dart';

class SignupScreen extends GetView<AuthController> {
  const SignupScreen({super.key});

  String? _passwordRule(String? value) => (value ?? '').length >= 8 ? null : 'Au moins 8 caractères.';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, leading: const AppBackButton()),
      body: SafeArea(
        child: ContentColumn(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(context.gap(24)),
            child: Form(
              key: controller.signupKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Reveal(child: Text(AppTexts.signupTitle, style: text.headlineMedium)),
                  SizedBox(height: context.gap(8)),
                  Reveal(
                    delay: const Duration(milliseconds: 80),
                    child: Text(AppTexts.signupSubtitle, style: text.bodyLarge?.copyWith(color: context.scheme.onSurfaceVariant)),
                  ),
                  SizedBox(height: context.gap(32)),
                  AppTextField(
                    kind: FieldKind.name,
                    label: AppTexts.fieldName,
                    controller: controller.signupName,
                    validator: (v) => AppValidator.validerVideText(AppTexts.fieldName, v),
                  ),
                  SizedBox(height: context.gap(16)),
                  AppTextField(
                    kind: FieldKind.email,
                    label: AppTexts.fieldEmail,
                    controller: controller.signupEmail,
                    validator: AppValidator.validerEmail,
                  ),
                  SizedBox(height: context.gap(16)),
                  AppTextField(
                    kind: FieldKind.newPassword,
                    label: AppTexts.fieldPassword,
                    controller: controller.signupPassword,
                    validator: _passwordRule,
                    onSubmitted: (_) => controller.signup(),
                    last: true,
                  ),
                  SizedBox(height: context.gap(12)),
                  PasswordChecklist(controller: controller.signupPassword),
                  SizedBox(height: context.gap(24)),
                  SubmitButton(busy: controller.busy, label: AppTexts.signupAction, onPressed: controller.signup),
                  SizedBox(height: context.gap(8)),
                  TextButton(onPressed: Get.back, child: const Text(AppTexts.haveAccount)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
