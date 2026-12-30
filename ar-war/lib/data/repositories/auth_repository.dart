import 'dart:convert';

import 'package:ar_war/data/models/user_model.dart';
import 'package:ar_war/utils/constants/storage_keys.dart';
import 'package:ar_war/utils/local_storage/storage_utility.dart';

/// Accès aux données d'authentification. Les contrôleurs parlent à ce repository, jamais à `AppHttpClient` directement.
///
/// Version de démonstration : la session est simulée en local. Pour brancher une vraie API :
/// ```dart
/// final json = await AppHttpClient.post('auth/login', {'email': email, 'password': password});
/// final user = UserModel.fromJson(json['user'] as Map<String, dynamic>);
/// ```
class AuthRepository {
  final AppLocalStorage _storage = AppLocalStorage();

  bool get isLoggedIn => _storage.readData<String>(StorageKeys.session) != null;

  Future<UserModel> login({required String email, required String password}) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (password.length < 6) throw Exception('Identifiants incorrects.');
    final user = UserModel(id: 'demo', name: email.split('@').first, email: email);
    await _saveSession(user);
    return user;
  }

  Future<UserModel> signup({required String name, required String email, required String password}) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final user = UserModel(id: 'demo', name: name, email: email);
    await _saveSession(user);
    return user;
  }

  Future<void> logout() => _storage.removeData(StorageKeys.session);

  Future<void> _saveSession(UserModel user) => _storage.saveData(StorageKeys.session, json.encode(user.toJson()));
}
