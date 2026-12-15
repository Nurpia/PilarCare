import 'package:flutter/foundation.dart';

import 'api_service.dart';
import '../storage/token_storage.dart';

class AuthService {
  final TokenStorage _storage = TokenStorage();

  // =====================================
  // LOGIN
  // =====================================

  Future<void> login({required String email, required String password}) async {
    final data = await ApiService.post('/api/v1/auth/login', {
      'email': email.trim(),
      'password': password,
    }, requiresAuth: false);

    await _saveTokens(data);
  }

  // =====================================
  // REFRESH TOKEN
  // =====================================

  Future<void> refreshToken() async {
    final refreshToken = await _storage.getRefreshToken();

    if (refreshToken == null || refreshToken.isEmpty) {
      throw const ApiException(
        'Sesi berakhir. Silakan login kembali.',
        statusCode: 401,
      );
    }

    final data = await ApiService.post('/api/v1/auth/refresh', {
      'refresh_token': refreshToken,
    }, requiresAuth: false);

    await _saveTokens(data);
  }

  // =====================================
  // SIMPAN TOKEN
  // =====================================

  Future<void> _saveTokens(dynamic data) async {
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Respons autentikasi tidak valid.');
    }

    final accessToken = data['access_token'];
    final refreshToken = data['refresh_token'];

    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty) {
      throw const ApiException('Token dari server tidak lengkap.');
    }

    await _storage.saveTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      tokenType: 'Bearer',
    );
  }

  // =====================================
  // PROFIL USER
  // =====================================

  Future<dynamic> getProfile() async {
    try {
      return await ApiService.get('/api/v1/auth/me');
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await refreshToken();

        return await ApiService.get('/api/v1/auth/me');
      }

      rethrow;
    }
  }

  // =====================================
  // CEK KEBERADAAN TOKEN
  // =====================================

  Future<bool> isLoggedIn() async {
    final token = await _storage.getAccessToken();

    return token != null && token.isNotEmpty;
  }

  // =====================================
  // LOGOUT
  // =====================================

  Future<void> logout() async {
    await _storage.clearTokens();

    final accessToken = await _storage.getAccessToken();

    final refreshToken = await _storage.getRefreshToken();

    if ((accessToken != null && accessToken.isNotEmpty) ||
        (refreshToken != null && refreshToken.isNotEmpty)) {
      throw const ApiException('Gagal membersihkan sesi pengguna.');
    }

    if (kDebugMode) {
      debugPrint('LOGOUT: Access token berhasil dihapus');

      debugPrint('LOGOUT: Refresh token berhasil dihapus');

      debugPrint('LOGOUT: Sesi lokal berhasil diakhiri');
    }
  }
}
