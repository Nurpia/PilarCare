import 'package:flutter/foundation.dart';

import 'api_service.dart';

class KoneksiWhatsAppService {
  static const String _channel = '/api/v1/admin/channel';

  // ==========================================
  // HELPER RESPONSE
  // ==========================================

  static Map<String, dynamic> asMap(dynamic data) {
    if (data is! Map) {
      throw const FormatException(
        'Format respons koneksi WhatsApp tidak sesuai.',
      );
    }

    return Map<String, dynamic>.from(data);
  }

  // ==========================================
  // INFORMASI PERANGKAT WHATSAPP
  // ==========================================

  static Future<Map<String, dynamic>> fetchChannel() async {
    final data = asMap(await ApiService.get(_channel));

    if (kDebugMode) {
      debugPrint('WHATSAPP CHANNEL: Berhasil mengambil data');
    }

    return data;
  }

  // ==========================================
  // STATUS KANAL WHATSAPP
  // ==========================================

  static Future<Map<String, dynamic>> fetchChannelStatus() async {
    final data = asMap(await ApiService.get('/api/v1/channel/status'));

    if (kDebugMode) {
      debugPrint('WHATSAPP STATUS: Berhasil mengambil data');
    }

    return data;
  }

  // ==========================================
  // SAMBUNGKAN ULANG
  // ==========================================

  static Future<Map<String, dynamic>> reconnect() async {
    return asMap(await ApiService.post('$_channel/reconnect', {}));
  }

  // ==========================================
  // LOGIN ULANG DAN QR CODE
  // ==========================================

  static Future<Map<String, dynamic>> login() async {
    return asMap(await ApiService.post('$_channel/login', {}));
  }

  // ==========================================
  // PUTUSKAN PERANGKAT
  // ==========================================

  static Future<Map<String, dynamic>> logout() async {
    return asMap(await ApiService.post('$_channel/logout', {}));
  }
}
