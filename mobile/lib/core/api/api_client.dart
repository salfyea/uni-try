import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

typedef TokenReader = Future<String?> Function();

class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.client,
    required this.readToken,
    this.onUnauthorized,
    // Render free butuh sekitar 1 menit untuk bangun dari tidur.
    this.timeout = const Duration(seconds: 75),
  });

  final Uri baseUrl;
  final http.Client client;
  final TokenReader readToken;
  final void Function()? onUnauthorized;
  final Duration timeout;

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<dynamic> post(String path, {Object? body}) =>
      _send('POST', path, body: body);
  Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);
  Future<dynamic> delete(
    String path, {
    Object? body,
    bool expireSession = true,
  }) => _send('DELETE', path, body: body, expireSession: expireSession);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool expireSession = true,
  }) async {
    final request =
        http.Request(
            method,
            baseUrl.resolve(path).replace(queryParameters: query),
          )
          ..headers['Content-Type'] = 'application/json'
          ..headers['Accept'] = 'application/json';
    final token = await readToken();
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await client.send(request).timeout(timeout),
      );
    } on TimeoutException {
      throw const ApiException('Server sedang bangun, coba lagi.');
    } on IOException {
      throw const ApiException('Tidak ada koneksi internet.');
    } on http.ClientException {
      throw const ApiException('Tidak ada koneksi internet.');
    }

    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (text.isEmpty) return null;
      try {
        return jsonDecode(text);
      } on FormatException {
        // Mis. halaman login Wi-Fi kampus yang membalas 200 berisi HTML.
        throw ApiException(genericError, status: response.statusCode);
      }
    }
    if (expireSession && response.statusCode == 401) onUnauthorized?.call();
    throw ApiException(_errorMessage(text), status: response.statusCode);
  }

  String _errorMessage(String text) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map && decoded['error'] is String) {
        return decoded['error'] as String;
      }
    } on FormatException {
      // HTML dari proxy Render saat server belum siap.
    }
    return genericError;
  }
}
