import 'package:flutter/foundation.dart';

/* Toutes les constantes d'API ici. Ne mets JAMAIS de clé secrète dans le dépôt (--dart-define ou fichier ignoré par git). */

class ApiConstants {
  ApiConstants._();

  static const String remoteUrl = String.fromEnvironment('API_URL', defaultValue: 'https://api.example.com');
  static const String localUrl = 'http://10.0.2.2:8000'; // émulateur Android → machine locale

  /// URL de base selon le mode de build.
  static String get baseUrl => kReleaseMode ? remoteUrl : localUrl;
}
