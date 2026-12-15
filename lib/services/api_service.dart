import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../storage/token_storage.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  static const String baseUrl = 'https://assist.pilarcare.id';

  static const Duration _timeout = Duration(seconds: 15);

  // =====================================
  // HELPER: BUILD URI
  // =====================================

  static Uri _buildUri(String endpoint) {
    if (endpoint.startsWith('http')) {
      return Uri.parse(endpoint);
    }

    return Uri.parse('$baseUrl$endpoint');
  }

  // =====================================
  // HELPER: BUILD HEADERS
  // =====================================

  static Future<Map<String, String>> _getHeaders({
    bool requiresAuth = true,
  }) async {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (requiresAuth) {
      final token = await TokenStorage().getAccessToken();

      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return headers;
  }

  // =====================================
  // HELPER: HANDLE RESPONSE
  // =====================================

  static dynamic _handleResponse(http.Response response) {
    final int statusCode = response.statusCode;

    if (statusCode >= 200 && statusCode < 300) {
      if (response.body.isEmpty) return null;

      try {
        return jsonDecode(response.body);
      } catch (_) {
        return response.body;
      }
    } else {
      String errorMessage = 'Terjadi kesalahan pada server ($statusCode)';

      try {
        final decoded = jsonDecode(response.body);

        if (decoded is Map && decoded.containsKey('detail')) {
          errorMessage = decoded['detail'].toString();
        } else if (decoded is Map && decoded.containsKey('message')) {
          errorMessage = decoded['message'].toString();
        }
      } catch (_) {
        if (response.body.isNotEmpty) {
          errorMessage = response.body;
        }
      }

      if (statusCode == 401) {
        throw const ApiException(
          'Sesi telah kedaluwarsa. Silakan login kembali.',
          statusCode: 401,
        );
      } else {
        throw ApiException(errorMessage, statusCode: statusCode);
      }
    }
  }

  // =====================================
  // GET API
  // =====================================

  static Future<dynamic> get(
    String endpoint, {
    Map<String, String>? queryParams,
    bool requiresAuth = true,
  }) async {
    try {
      Uri uri = _buildUri(endpoint);

      if (queryParams != null && queryParams.isNotEmpty) {
        final Map<String, dynamic> combinedQuery = Map.from(
          uri.queryParameters,
        );

        combinedQuery.addAll(queryParams);

        uri = uri.replace(queryParameters: combinedQuery);
      }

      final response = await http
          .get(uri, headers: await _getHeaders(requiresAuth: requiresAuth))
          .timeout(_timeout);

      return _handleResponse(response);
    } on TimeoutException {
      throw const ApiException('Koneksi terlalu lama (Timeout).');
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. '
        'Periksa koneksi internet Anda.',
      );
    } catch (e) {
      if (e is ApiException) rethrow;

      throw ApiException('Kesalahan tidak terduga: $e');
    }
  }

  // =====================================
  // POST API
  // MENDUKUNG CUSTOM TIMEOUT
  // =====================================

  static Future<dynamic> post(
    String endpoint,
    Map<String, dynamic> data, {
    bool requiresAuth = true,
    Duration timeout = _timeout,
  }) async {
    try {
      final response = await http
          .post(
            _buildUri(endpoint),

            headers: await _getHeaders(requiresAuth: requiresAuth),

            body: jsonEncode(data),
          )
          .timeout(timeout);

      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        'Server belum memberikan respons dalam '
        '${timeout.inSeconds} detik (Timeout).',
      );
    } on http.ClientException {
      throw const ApiException('Tidak dapat terhubung ke server.');
    }
  }

  // =====================================
  // PUT API
  // =====================================

  static Future<dynamic> put(String endpoint, Map<String, dynamic> data) async {
    try {
      final response = await http
          .put(
            _buildUri(endpoint),

            headers: await _getHeaders(),

            body: jsonEncode(data),
          )
          .timeout(_timeout);

      return _handleResponse(response);
    } on TimeoutException {
      throw const ApiException('Koneksi terlalu lama.');
    } on http.ClientException {
      throw const ApiException('Tidak dapat terhubung ke server.');
    }
  }

  // =====================================
  // PATCH API
  // =====================================

  static Future<dynamic> patch(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http
          .patch(
            _buildUri(endpoint),

            headers: await _getHeaders(),

            body: jsonEncode(data),
          )
          .timeout(_timeout);

      return _handleResponse(response);
    } on TimeoutException {
      throw const ApiException('Koneksi terlalu lama.');
    } on http.ClientException {
      throw const ApiException('Tidak dapat terhubung ke server.');
    }
  }

  // =====================================
  // DELETE API
  // =====================================

  static Future<dynamic> delete(String endpoint) async {
    try {
      final response = await http
          .delete(_buildUri(endpoint), headers: await _getHeaders())
          .timeout(_timeout);

      return _handleResponse(response);
    } on TimeoutException {
      throw const ApiException('Koneksi terlalu lama.');
    } on http.ClientException {
      throw const ApiException('Tidak dapat terhubung ke server.');
    }
  }
}
