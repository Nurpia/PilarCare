import 'api_service.dart';

class ChatService {
  static const String _path = '/api/v1/conversations';

  // Mengambil daftar percakapan per halaman
  static Future<Map<String, dynamic>> fetchConversationPage({
    int limit = 30,
    int? cursor,
    String? mode,
  }) async {
    final data = await ApiService.get(
      _path,
      queryParams: {
        'limit': limit.toString(),
        if (cursor != null) 'cursor': cursor.toString(),
        if (mode != null && mode.isNotEmpty)
          'mode': mode == 'CS' ? 'HUMAN' : mode,
      },
    );

    if (data is! Map) {
      throw const FormatException('Format daftar percakapan tidak sesuai.');
    }

    return Map<String, dynamic>.from(data);
  }

  // Membaca daftar percakapan dari JSON
  static List<dynamic> conversationItems(Map<String, dynamic> data) {
    final items = data['items'] ?? data['conversations'] ?? data['data'];

    if (items is! List) {
      throw const FormatException('Field daftar percakapan tidak ditemukan.');
    }

    return items;
  }

  // Mempertahankan fungsi lama
  static Future<List<dynamic>> fetchConversations({
    String mode = 'CS',
    int limit = 50,
    int? cursor,
  }) async {
    final page = await fetchConversationPage(
      mode: mode,
      limit: limit,
      cursor: cursor,
    );

    return conversationItems(page);
  }

  // Mengambil detail percakapan
  static Future<Map<String, dynamic>> fetchConversation(String id) async {
    final data = await ApiService.get('$_path/${Uri.encodeComponent(id)}');

    if (data is! Map) {
      throw const FormatException('Format detail percakapan tidak sesuai.');
    }

    return Map<String, dynamic>.from(data);
  }

  // Mengirim pesan
  static Future<void> sendMessage(String id, String text) async {
    await ApiService.post('$_path/${Uri.encodeComponent(id)}/messages', {
      'text': text,
    });
  }

  // Mengambil alih percakapan
  static Future<void> takeOver(String id) async {
    await ApiService.post('$_path/${Uri.encodeComponent(id)}/takeover', {});
  }

  // Mengembalikan percakapan ke AI
  static Future<void> release(String id) async {
    await ApiService.post('$_path/${Uri.encodeComponent(id)}/release', {});
  }

  // Menyelesaikan percakapan
  static Future<void> close(String id) async {
    await ApiService.post('$_path/${Uri.encodeComponent(id)}/close', {});
  }
}
