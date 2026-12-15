import 'package:flutter/foundation.dart';

import 'api_service.dart';

typedef UserData = Map<String, dynamic>;

class PenggunaAksesService {
  static const String _path = '/api/v1/users';

  static const List<String> allRoles = ['owner', 'admin', 'cs', 'viewer'];

  // ==========================================
  // IDENTITAS AKUN SENDIRI
  // ==========================================

  static Future<UserData> fetchMe() async {
    final response = await ApiService.get('/api/v1/auth/me');

    if (response is! Map ||
        response['id'] is! int ||
        response['tenant_id'] is! int ||
        response['role'] is! String) {
      throw const FormatException('Format identitas pengguna tidak sesuai.');
    }

    return UserData.from(response);
  }

  // ==========================================
  // DAFTAR PENGGUNA
  // ==========================================

  static Future<List<UserData>> fetchUsers() async {
    final users = <UserData>[];
    final ids = <int>{};

    int offset = 0;

    while (true) {
      final response = await ApiService.get(
        _path,
        queryParams: {'limit': '25', 'offset': offset.toString()},
      );

      if (response is! Map ||
          response['items'] is! List ||
          response['total'] is! int ||
          response['offset'] != offset) {
        throw const FormatException('Format daftar pengguna tidak sesuai.');
      }

      final items = response['items'] as List;
      final total = response['total'] as int;

      for (final item in items) {
        if (item is! Map ||
            item['id'] is! int ||
            item['tenant_id'] is! int ||
            item['name'] is! String ||
            item['email'] is! String ||
            item['role'] is! String ||
            item['is_active'] is! bool) {
          throw const FormatException('Format data pengguna tidak sesuai.');
        }

        if (!ids.add(item['id'] as int)) {
          throw const FormatException('Terdapat data pengguna duplikat.');
        }

        users.add(UserData.from(item));
      }

      offset += items.length;

      if (offset >= total) break;

      if (items.isEmpty) {
        throw const FormatException('Daftar pengguna belum lengkap.');
      }
    }

    if (kDebugMode) {
      final active = users.where((user) => user['is_active'] == true).length;

      debugPrint(
        'PENGGUNA & AKSES: ${users.length} pengguna, '
        '$active aktif',
      );
    }

    return users;
  }

  // ==========================================
  // TAMBAH PENGGUNA
  // ==========================================

  static Future<void> createUser({
    required String email,
    required String name,
    required String role,
    required String password,
  }) async {
    await ApiService.post(_path, {
      'email': email.trim(),
      'name': name.trim(),
      'role': role,
      'password': password,
    });
  }

  // ==========================================
  // UBAH PENGGUNA
  // ==========================================

  static Future<void> updateUser(int id, UserData changes) async {
    if (changes.isEmpty) return;

    await ApiService.patch('$_path/$id', changes);
  }

  // ==========================================
  // RESET PASSWORD
  // ==========================================

  static Future<void> resetPassword({
    required int id,
    required String newPassword,
  }) async {
    await ApiService.post('$_path/$id/password', {'new_password': newPassword});
  }

  // ==========================================
  // HAPUS PENGGUNA
  // ==========================================

  static Future<void> deleteUser(int id) async {
    await ApiService.delete('$_path/$id');
  }

  // ==========================================
  // HAK AKSES DAN PILIHAN PERAN
  // ==========================================

  static bool canAccess(dynamic role) {
    return role == 'owner' || role == 'admin';
  }

  static List<String> allowedRoles(dynamic role) {
    if (role == 'owner') {
      return List<String>.of(allRoles);
    }

    if (role == 'admin') {
      return ['admin', 'cs', 'viewer'];
    }

    return [];
  }

  // ==========================================
  // LABEL PERAN
  // ==========================================

  static String roleLabel(dynamic role) {
    switch (role) {
      case 'owner':
        return 'Pemilik';

      case 'admin':
        return 'Admin';

      case 'cs':
        return 'Petugas CS';

      case 'viewer':
        return 'Pemantau';

      default:
        return 'Belum diketahui';
    }
  }

  static String statusLabel(dynamic active) {
    if (active == true) return 'Aktif';

    if (active == false) return 'Nonaktif';

    return 'Belum diketahui';
  }
}
