import 'package:flutter/material.dart';

/// Couleurs de l'affichage tête haute. Elles sont posées sur l'image de la caméra, pas sur une surface du thème :
/// blanc pour l'information, une couleur seulement quand elle veut dire quelque chose.
abstract final class GameColors {
  static const hud = Color(0xFFFFFFFF);
  static const hudDim = Color(0x8CFFFFFF);
  static const hudFaint = Color(0x33FFFFFF);
  static const plate = Color(0xA6090B0D);
  static const ink = Color(0xFF050607);
  static const shade = Color(0x73000000);
  static const danger = Color(0xFFFF3B2F);
  static const low = Color(0xFFFFC629);
  static const accent = Color(0xFFFF6A2B);
  static const heal = Color(0xFF7CF29A);
  static const critical = Color(0xFFFFD84D);
  static const enemy = Color(0xFFFF5A4A);
  static const ally = Color(0xFF6CC7FF);
  static const tracer = Color(0xFFFFB37A);
  static const spark = Color(0xFFFFD9A0);
  static const brassDark = Color(0xFF5A3A12);
  static const brass = Color(0xFFB98A35);
  static const brassLight = Color(0xFFFFE9A8);
  static const hullDark = Color(0xFF4A0D0A);
  static const hull = Color(0xFFB32A20);
  static const hullLight = Color(0xFFFF9A86);
  static const lens = Color(0xFF16241C);
}
