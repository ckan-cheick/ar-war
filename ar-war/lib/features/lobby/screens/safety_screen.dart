import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Première ouverture : jouer en bougeant dans le monde réel demande quelques règles.
class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, scheme = context.scheme;
    return Scaffold(
      body: SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 36, vertical: 20),
        child: Row(children: [
          Expanded(
            flex: 4,
            child: Center(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(GameTexts.safetyTitle, style: text.displaySmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Text(GameTexts.safetyCamera, style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  ProfileRepository.instance.markSafetyDone();
                  Get.offAllNamed<void>(AppRoutes.lobby);
                },
                child: const Text(GameTexts.safetyOk),
              ),
            ]))),
          ),
          const SizedBox(width: 40),
          Expanded(
            flex: 5,
            child: Center(
              child: SingleChildScrollView(
                child: Column(children: [
                  for (final (i, rule) in GameTexts.safetyRules.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 34, child: Text('${i + 1}', style: text.headlineSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700, height: 1))),
                        Expanded(child: Text(rule, style: text.bodyLarge)),
                      ]),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
