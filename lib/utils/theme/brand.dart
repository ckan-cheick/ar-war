// Identité d'AR WAR : le SEUL endroit où l'on déclare la couleur de marque, la forme (variante) et le mouvement.
// Raisons de ces choix : DESIGN.md.

import 'package:flutter/material.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:ar_war/utils/theme/motion_personality.dart';

/// Orange de sécurité des douilles et des gilets de tir.
const Color brandAccent = Color(0xFFFF5A1F);

/// Angles vifs : matériel militaire.
const DesignVariant appVariant = DesignVariant.sharp;

/// Mouvements rapides et francs.
final MotionTheme appMotion = MotionTheme.energetic;

/// Étroite : les chiffres et les titres tiennent en paysage.
const String appFontFamily = 'RobotoCondensed';
