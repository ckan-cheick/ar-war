import 'dart:convert';

import 'package:ar_war/utils/constants/api_constants.dart';
import 'package:http/http.dart' as http;

/// Client HTTP minimal (JSON). Utilisé par les repositories de `lib/data/repositories/`, jamais directement par un écran.
class AppHttpClient {
  AppHttpClient._();

  static const Duration _timeout = Duration(seconds: 20);
  static const Map<String, String> _headers = {'Content-Type': 'application/json', 'Accept': 'application/json'};

  static Uri _uri(String endpoint) => Uri.parse('${ApiConstants.baseUrl}/$endpoint');

  static Future<Map<String, dynamic>> get(String endpoint) async {
    final response = await http.get(_uri(endpoint), headers: _headers).timeout(_timeout);
    return _handleResponse(response);
  }

  static Future<Map<String, dynamic>> post(String endpoint, Object? data) async {
    final response = await http.post(_uri(endpoint), headers: _headers, body: json.encode(data)).timeout(_timeout);
    return _handleResponse(response);
  }

  static Future<Map<String, dynamic>> put(String endpoint, Object? data) async {
    final response = await http.put(_uri(endpoint), headers: _headers, body: json.encode(data)).timeout(_timeout);
    return _handleResponse(response);
  }

  static Future<Map<String, dynamic>> delete(String endpoint) async {
    final response = await http.delete(_uri(endpoint), headers: _headers).timeout(_timeout);
    return _handleResponse(response);
  }

  static Map<String, dynamic> _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return <String, dynamic>{};
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Échec de la requête : ${response.statusCode}');
  }
}
