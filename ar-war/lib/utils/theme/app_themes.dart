// Les trois thèmes RÉELS de l'app : {'clair', 'sombre', 'black'}.
// Construits depuis brand.dart (couleur de marque + variante + mouvement) : aucune couleur ici.

import 'package:flutter/material.dart';
import 'package:ar_war/common/widgets/adaptive_platform.dart';
import 'package:ar_war/utils/theme/brand.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:ar_war/utils/theme/motion_personality.dart';

Map<String, ThemeData> appThemes() {
  final built = buildThemes(AppPalette.fromAccent(brandAccent), appVariant, fontFamily: appFontFamily);
  return {
    for (final e in built.entries)
      e.key: withNativeTransitions(withMotion(
        // Piste discrète : une barre vide ne doit pas ressembler à une barre pleine.
        e.value.copyWith(progressIndicatorTheme: ProgressIndicatorThemeData(linearTrackColor: e.value.colorScheme.outlineVariant)),
        appMotion,
      )),
  };
}
