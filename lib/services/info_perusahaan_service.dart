import 'package:flutter/foundation.dart';

import 'api_service.dart';

class InfoTopik {
  final String topic;
  final String content;
  final String? label;

  const InfoTopik({required this.topic, required this.content, this.label});

  factory InfoTopik.fromJson(Map<String, dynamic> json) {
    final topic = json['topic'];
    final content = json['content'];

    if (topic is! String ||
        topic.trim().isEmpty ||
        !json.containsKey('content') ||
        (content != null && content is! String)) {
      throw const FormatException('Format topik informasi tidak sesuai.');
    }

    return InfoTopik(
      topic: topic,
      content: content as String? ?? '',
      label: (json['label'] ?? json['title'])?.toString(),
    );
  }

  bool get isFilled => content.trim().isNotEmpty;
}

class InfoPerusahaanService {
  static const String _path = '/api/v1/admin/info';

  // ==========================================
  // AMBIL INFO PERUSAHAAN
  // ==========================================

  static Future<List<InfoTopik>> fetchInfo() async {
    final response = await ApiService.get(_path);

    if (response is! List || response.any((item) => item is! Map)) {
      throw const FormatException(
        'Format respons info perusahaan tidak sesuai.',
      );
    }

    final data = response.map((item) {
      return InfoTopik.fromJson(Map<String, dynamic>.from(item as Map));
    }).toList();

    if (data.map((item) => item.topic).toSet().length != data.length) {
      throw const FormatException('Terdapat topik informasi yang duplikat.');
    }

    final filled = data.where((item) => item.isFilled).length;

    if (kDebugMode) {
      debugPrint(
        'INFO PERUSAHAAN: ${data.length} topik, '
        '$filled terisi',
      );
    }

    return data;
  }

  // ==========================================
  // SIMPAN INFORMASI PER TOPIK
  // ==========================================

  static Future<void> updateInfo({
    required String topic,
    required String content,
  }) async {
    if (topic.trim().isEmpty) {
      throw ArgumentError('Topik tidak boleh kosong.');
    }

    final encodedTopic = Uri.encodeComponent(topic);

    await ApiService.put('$_path/$encodedTopic', {'content': content});

    if (kDebugMode) {
      debugPrint('INFO PERUSAHAAN: PUT berhasil');
    }
  }
}
