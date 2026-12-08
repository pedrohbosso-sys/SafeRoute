import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Retorna a URL base da API conforme o ambiente de execução.
String resolveApiBase() {
  const configured = String.fromEnvironment('API_BASE_URL');
  if (configured.isNotEmpty) {
    if (kIsWeb && configured.startsWith('/')) {
      return '${Uri.base.origin}${configured.replaceAll(RegExp(r'/$'), '')}';
    }
    return configured.replaceAll(RegExp(r'/$'), '');
  }
  if (kIsWeb) return '${Uri.base.origin}/api';
  return 'http://10.0.2.2:3003/api';
}

/// Cliente HTTP responsável pela comunicação com a API SafeRoute.
class SafeRouteApi {
  SafeRouteApi(this.baseUrl, {this.token});

  final String baseUrl;
  String? token;

  Future<dynamic> request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final response = await _send(Uri.parse('$baseUrl$path'), method, body);
    final decoded =
        response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map ? decoded['error'] : null;
      throw Exception(message ?? 'Erro HTTP ${response.statusCode}');
    }
    return decoded;
  }

  Future<http.Response> _send(
    Uri uri,
    String method,
    Map<String, dynamic>? body,
  ) {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null && token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final encoded = body == null ? null : jsonEncode(body);
    return switch (method) {
      'POST' => http.post(uri, headers: headers, body: encoded),
      'PUT' => http.put(uri, headers: headers, body: encoded),
      'PATCH' => http.patch(uri, headers: headers, body: encoded),
      'DELETE' => http.delete(uri, headers: headers),
      _ => http.get(uri, headers: headers),
    };
  }
}
