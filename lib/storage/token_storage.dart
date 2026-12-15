import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  static const _storage = FlutterSecureStorage();

  // Menyimpan token setelah login
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    String tokenType = 'Bearer',
  }) async {
    await _storage.write(key: 'access_token', value: accessToken);

    await _storage.write(key: 'refresh_token', value: refreshToken);

    await _storage.write(key: 'token_type', value: tokenType);
  }

  // Mengambil access token
  Future<String?> getAccessToken() async {
    return await _storage.read(key: 'access_token');
  }

  // Mengambil refresh token
  Future<String?> getRefreshToken() async {
    return await _storage.read(key: 'refresh_token');
  }

  // Menghapus token saat logout
  Future<void> clearTokens() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'refresh_token');
    await _storage.delete(key: 'token_type');
  }
}
