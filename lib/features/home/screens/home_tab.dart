import 'package:flutter/material.dart';
import 'package:ar_war/common/widgets/illustrations.dart';
import 'package:ar_war/common/widgets/loaders.dart';
import 'package:ar_war/common/widgets/responsive.dart';
import 'package:ar_war/features/home/controllers/home_controller.dart';
import 'package:ar_war/utils/constants/enums.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:get/get.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

/// Onglet d'accueil : point de départ de ton app. Montre le motif « chargement → contenu » sans clignotement.
class HomeTab extends GetView<HomeController> {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppTexts.homeTitle)),
      body: ContentColumn(
        child: Obx(
          () => LoadingSwitcher(
            loading: controller.state.value == ViewState.loading,
            loader: const SkeletonRows(),
            content: EmptyState(
              visual: Icon(IconsaxPlusBold.element_3, size: 64, color: context.scheme.primary),
              title: AppTexts.homeEmptyTitle,
              message: AppTexts.homeEmptyMessage,
              action: TextButton(onPressed: controller.load, child: const Text(AppTexts.retry)),
            ),
          ),
        ),
      ),
    );
  }
}
