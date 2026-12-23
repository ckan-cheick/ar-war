import 'package:flutter/material.dart';
import 'package:ar_war/common/widgets/forms.dart';
import 'package:ar_war/common/widgets/hook_text.dart';
import 'package:ar_war/common/widgets/responsive.dart';
import 'package:ar_war/features/authentication/controllers/auth_controller.dart';
import 'package:ar_war/features/authentication/widgets/submit_button.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:ar_war/utils/validators/validation.dart';
import 'package:get/get.dart';

class LoginScreen extends GetView<AuthController> {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ContentColumn(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(context.gap(24)),
            child: Form(
              key: controller.loginKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: context.gap(32)),
                  Reveal(child: Text(AppTexts.loginTitle, style: text.headlineMedium)),
                  SizedBox(height: context.gap(8)),
                  Reveal(
                    delay: const Duration(milliseconds: 80),
                    child: Text(AppTexts.loginSubtitle, style: text.bodyLarge?.copyWith(color: context.scheme.onSurfaceVariant)),
                  ),
                  SizedBox(height: context.gap(32)),
                  AppTextField(
                    kind: FieldKind.email,
                    label: AppTexts.fieldEmail,
                    controller: controller.loginEmail,
                    validator: AppValidator.validerEmail,
                  ),
                  SizedBox(height: context.gap(16)),
                  AppTextField(
                    kind: FieldKind.password,
                    label: AppTexts.fieldPassword,
                    controller: controller.loginPassword,
                    validator: AppValidator.validerMotDePasse,
                    onSubmitted: (_) => controller.login(),
                    last: true,
                  ),
                  SizedBox(height: context.gap(24)),
                  SubmitButton(busy: controller.busy, label: AppTexts.loginAction, onPressed: controller.login),
                  SizedBox(height: context.gap(8)),
                  TextButton(onPressed: controller.goToSignup, child: const Text(AppTexts.noAccount)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
