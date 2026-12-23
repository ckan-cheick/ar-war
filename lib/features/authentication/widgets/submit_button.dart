import 'package:flutter/material.dart';
import 'package:ar_war/utils/constants/sizes.dart';
import 'package:get/get.dart';

/// Bouton principal d'un formulaire : grisé dès le premier tap, indicateur dans le bouton pendant l'envoi.
class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.busy, required this.label, required this.onPressed});

  final RxBool busy;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => FilledButton(
        onPressed: busy.value ? null : onPressed,
        child: busy.value
            ? const SizedBox(
                width: AppSizes.loadingIndicatorSize,
                height: AppSizes.loadingIndicatorSize,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(label),
      ),
    );
  }
}
