import 'package:flutter/material.dart';
import 'package:ar_war/common/widgets/hook_text.dart';
import 'package:ar_war/common/widgets/responsive.dart';
import 'package:ar_war/features/onboarding/controllers/onboarding_controller.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:get/get.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

/// Écran d'accroche : titre qui entre mot par mot, phrase d'appui, bouton EN DERNIER (HeroIntro).
class OnboardingScreen extends GetView<OnboardingController> {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return Scaffold(
      body: SafeArea(
        child: ContentColumn(
          child: Padding(
            padding: EdgeInsets.all(context.gap(24)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                  child: Padding(
                    padding: EdgeInsets.all(context.gap(20)),
                    child: Icon(IconsaxPlusBold.magicpen, size: 40, color: scheme.primary),
                  ),
                ),
                SizedBox(height: context.gap(32)),
                HeroIntro(
                  title: AppTexts.onboardingTitle,
                  hook: AppTexts.onboardingHook,
                  emphasis: const {AppTexts.onboardingEmphasis},
                  cta: FilledButton(onPressed: controller.finish, child: const Text(AppTexts.start)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
