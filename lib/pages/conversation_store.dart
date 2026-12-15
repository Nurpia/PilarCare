import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/chat_service.dart';

// =============================================
// MODEL CONVERSATION
// =============================================
class Conversation {
  final String id;

  String phone;
  String name;
  String company;
  String purpose;
  String lastMessage;
  String lastTime;
  String stage;
  String label;

  bool isHandledByCS;
  bool isFinished;

  final bool isLocalOnly;
  int? assignedUserId;

  final List<Map<String, dynamic>> messages;

  Conversation({
    required this.id,
    required this.phone,
    this.name = 'Belum tersedia',
    this.company = '',
    this.purpose = '',
    this.lastMessage = '',
    this.lastTime = '',
    this.stage = 'product_info',
    this.label = '',
    this.isHandledByCS = false,
    this.isFinished = false,
    this.isLocalOnly = false,
    this.assignedUserId,
    List<Map<String, dynamic>>? messages,
  }) : messages = messages ?? [];

  bool get isHandledByAI => !isHandledByCS && !isFinished;
}

// =============================================
// CONVERSATION STORE
// =============================================
class ConversationStore extends ChangeNotifier {
  ConversationStore._();

  static final ConversationStore instance = ConversationStore._();

  final List<Conversation> _conversations = [];

  bool isLoading = false;
  String? errorMessage;

  int? _serverCsCount;
  int? _serverAiCount;

  final Set<String> _loadingMessages = {};
  final Set<String> _busyConversations = {};

  final Map<String, String> _messageErrors = {};

  // =============================================
  // DAFTAR PERCAKAPAN
  // =============================================
  List<Conversation> get conversations => List.unmodifiable(_conversations);

  List<Conversation> get csConversations => _conversations
      .where((c) => c.isHandledByCS && !c.isFinished && !c.isLocalOnly)
      .toList();

  List<Conversation> get aiConversations =>
      _conversations.where((c) => c.isHandledByAI && !c.isLocalOnly).toList();

  int get csCount => _serverCsCount ?? csConversations.length;

  int get aiCount => _serverAiCount ?? aiConversations.length;

  bool isLoadingMessages(String id) => _loadingMessages.contains(id);

  bool isBusy(String id) => _busyConversations.contains(id);

  String? messageError(String id) => _messageErrors[id];

  // =============================================
  // PENANGANAN ERROR
  // =============================================
  static String describeError(Object e) {
    if (e is ApiException) {
      switch (e.statusCode) {
        case 401:
          return 'Sesi berakhir. Silakan login kembali.';

        case 403:
          return 'Akun tidak memiliki akses.';

        case 404:
          return 'Data atau endpoint tidak ditemukan.';

        case 422:
          return 'Data atau parameter belum sesuai (422).';

        default:
          return e.statusCode == null
              ? 'Gagal terhubung. Periksa koneksi dan coba lagi.'
              : 'Permintaan gagal (${e.statusCode}).';
      }
    }

    if (e is FormatException) {
      return e.message;
    }

    if (e is StateError) {
      return e.message.toString();
    }

    return 'Terjadi kesalahan. Silakan coba lagi.';
  }

  // =============================================
  // FETCH SELURUH PERCAKAPAN
  // =============================================
  Future<void> fetchAllConversations() async {
    if (isLoading) return;

    isLoading = true;
    errorMessage = null;

    notifyListeners();

    try {
      final results = <String, Conversation>{};
      final visited = <int>{};

      int? cursor;
      int? serverCs;
      int? serverAi;

      int pageNumber = 0;

      do {
        pageNumber++;

        if (pageNumber > 100) {
          throw const FormatException('Batas pengambilan halaman tercapai.');
        }

        final page = await ChatService.fetchConversationPage(cursor: cursor);

        // Mengambil jumlah CS dan AI dari backend
        if (pageNumber == 1 && page['counts'] is Map) {
          final counts = page['counts'] as Map;

          serverCs = _asInt(counts['cs']);
          serverAi = _asInt(counts['ai']);
        }

        final items = ChatService.conversationItems(page);

        for (final item in items) {
          if (item is! Map) {
            throw const FormatException('Item percakapan tidak valid.');
          }

          final conversation = _fromJson(item);

          results.putIfAbsent(conversation.id, () => conversation);
        }

        // Pagination
        final next = page['next_cursor'];

        if (next == null) {
          cursor = null;
        } else {
          final parsed = _asInt(next);

          if (parsed == null || !visited.add(parsed)) {
            throw const FormatException('Cursor pagination tidak valid.');
          }

          cursor = parsed;
        }
      } while (cursor != null);

      // Mempertahankan riwayat chat yang sudah dimuat
      for (final conv in results.values) {
        final previous = findById(conv.id);

        if (previous != null && !previous.isLocalOnly) {
          conv.messages.addAll(previous.messages);
        }
      }

      // Mempertahankan kontak lokal
      final local = _conversations.where((c) => c.isLocalOnly).toList();

      _conversations
        ..clear()
        ..addAll(results.values)
        ..addAll(local.where((c) => !results.containsKey(c.id)));

      _serverCsCount = serverCs;
      _serverAiCount = serverAi;

      debugPrint(
        'Inbox berhasil dimuat: '
        'CS=${csConversations.length}/$csCount, '
        'AI=${aiConversations.length}/$aiCount, '
        'halaman=$pageNumber',
      );
    } catch (e) {
      errorMessage = describeError(e);

      _serverCsCount = null;
      _serverAiCount = null;

      debugPrint('Inbox gagal: ${e.runtimeType}');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // =============================================
  // KONVERSI DATA INTEGER
  // =============================================
  static int? _asInt(dynamic value) {
    return int.tryParse(value?.toString() ?? '');
  }

  // =============================================
  // MAPPING JSON BACKEND
  // =============================================
  Conversation _fromJson(Map item) {
    final id = (item['id'] ?? '').toString();

    if (id.isEmpty) {
      throw const FormatException('ID percakapan tidak ditemukan.');
    }

    final mode = (item['mode'] ?? '').toString().trim().toUpperCase();

    if (!(const ['HUMAN', 'AI', 'CLOSED']).contains(mode)) {
      throw const FormatException('Mode percakapan backend belum dikenali.');
    }

    return Conversation(
      id: id,

      phone: (item['wa_contact'] ?? '').toString(),

      name: (item['patient_name'] ?? 'Belum tersedia').toString(),

      lastMessage: (item['last_message'] ?? '').toString(),

      lastTime: _formatTime(
        (item['last_inbound_at'] ?? item['opened_at'] ?? '').toString(),
      ),

      stage: (item['stage'] ?? '').toString(),

      label: _label(item['label']),

      isHandledByCS: mode == 'HUMAN',

      isFinished: mode == 'CLOSED',

      assignedUserId: _asInt(item['assigned_user_id']),
    );
  }

  // =============================================
  // MAPPING LABEL
  // =============================================
  String _label(dynamic raw) {
    final value = (raw ?? '').toString().trim();

    switch (value.toLowerCase()) {
      // DARURAT
      case 'emergency':
      case 'urgent':
      case 'darurat':
        return 'Darurat';

      // KELUHAN PASIEN
      case 'complaint':
      case 'patient_complaint':
      case 'keluhan':
        return 'Keluhan';

      // PERTANYAAN MEDIS
      case 'medical':
      case 'medical_question':
      case 'medical_inquiry':
        return 'Pertanyaan Medis';

      // TANYA BIAYA
      case 'cost':
      case 'cost_question':
      case 'pricing':
      case 'price_question':
        return 'Tanya Biaya';

      // MINTA PETUGAS
      case 'user_request':
        return 'Minta Petugas';

      // DI LUAR KEMAMPUAN AI
      case 'out_of_scope':
      case 'unsupported':
      case 'di luar cakupan':
      case 'di luar yang bisa dijawab ai':
      case 'di luar kemampuan ai':
        return 'Di Luar Cakupan';

      // AI TIDAK YAKIN
      case 'uncertain':
      case 'ai_uncertain':
      case 'low_confidence':
        return 'AI Tidak Yakin';

      // GANGGUAN SISTEM
      case 'system_error':
      case 'system_failure':
      case 'technical_error':
        return 'Gangguan Sistem';

      // TIDAK ADA LABEL
      case '':
      case 'null':
        return '';

      // LABEL LAIN DARI BACKEND
      default:
        return value;
    }
  }

  // =============================================
  // FORMAT WAKTU
  // =============================================
  String _formatTime(String raw) {
    if (raw.isEmpty) return '';

    final dt = DateTime.tryParse(raw)?.toLocal();

    if (dt == null) return raw;

    final hour = dt.hour.toString().padLeft(2, '0');

    final minute = dt.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  // =============================================
  // FETCH DETAIL DAN RIWAYAT CHAT
  // SUDAH DISESUAIKAN DENGAN JSON BACKEND
  // =============================================
  Future<void> fetchConversationMessages(String id) async {
    if (!_loadingMessages.add(id)) return;

    _messageErrors.remove(id);

    notifyListeners();

    try {
      final conv = _requireServerConversation(id);

      final data = await ChatService.fetchConversation(id);

      final rawMessages = data['messages'];

      if (rawMessages is! List) {
        throw const FormatException('Format riwayat percakapan tidak valid.');
      }

      final mapped = <Map<String, dynamic>>[];

      for (final msg in rawMessages) {
        if (msg is! Map) {
          throw const FormatException('Format pesan tidak valid.');
        }

        // =====================================
        // IDENTITAS PENGIRIM
        // =====================================
        final rawSender = (msg['sender'] ?? '').toString().trim().toLowerCase();

        final direction = (msg['direction'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

        String sender;

        switch (rawSender) {
          case 'patient':
          case 'user':
            sender = 'Pasien';
            break;

          case 'ai':
            sender = 'AI';
            break;

          case 'cs':
          case 'human':
            sender = 'CS';
            break;

          case 'system':
            sender = 'System';
            break;

          default:
            if (msg['is_staff'] == true) {
              sender = 'CS';
            } else if (direction == 'in') {
              sender = 'Pasien';
            } else {
              sender = 'Unknown';
            }
        }

        // =====================================
        // ISI PESAN
        // Backend menggunakan field body
        // =====================================
        final messageBody = (msg['body'] ?? msg['text'] ?? '').toString();

        final messageType = (msg['type'] ?? 'text').toString();

        final createdAt = (msg['created_at'] ?? '').toString();

        // =====================================
        // MEMASUKKAN DATA PESAN
        // =====================================
        mapped.add({
          'id': msg['id'],

          'sender': sender,

          'direction': direction,

          'text': messageBody.isNotEmpty
              ? messageBody
              : messageType == 'text'
              ? '[Pesan kosong]'
              : '[Pesan $messageType]',

          'type': messageType,

          'status': msg['status'],

          'time': _formatTime(createdAt),

          'created_at': createdAt,
        });
      }

      // =====================================
      // URUTKAN PESAN TERLAMA KE TERBARU
      // =====================================
      mapped.sort((a, b) {
        final timeA = DateTime.tryParse(a['created_at'].toString());

        final timeB = DateTime.tryParse(b['created_at'].toString());

        if (timeA != null && timeB != null) {
          final result = timeA.compareTo(timeB);

          if (result != 0) {
            return result;
          }
        }

        final idA = _asInt(a['id']) ?? 0;
        final idB = _asInt(b['id']) ?? 0;

        return idA.compareTo(idB);
      });

      final current = findById(id) ?? conv;

      // =====================================
      // PERBARUI INFORMASI PERCAKAPAN
      // =====================================
      current.phone = (data['wa_contact'] ?? current.phone).toString();

      current.name = (data['patient_name'] ?? current.name).toString();

      current.lastMessage = (data['last_message'] ?? current.lastMessage)
          .toString();

      current.stage = (data['stage'] ?? current.stage).toString();

      if (data.containsKey('label')) {
        current.label = _label(data['label']);
      }

      if (data['last_inbound_at'] != null) {
        current.lastTime = _formatTime(data['last_inbound_at'].toString());
      }

      if (data.containsKey('assigned_user_id')) {
        current.assignedUserId = _asInt(data['assigned_user_id']);
      }

      // =====================================
      // PERBARUI STATUS AI DAN CS
      // =====================================
      final previousCS = current.isHandledByCS;
      final previousFinished = current.isFinished;

      final mode = (data['mode'] ?? '').toString().trim().toUpperCase();

      switch (mode) {
        case 'HUMAN':
          current.isHandledByCS = true;
          current.isFinished = false;
          break;

        case 'AI':
          current.isHandledByCS = false;
          current.isFinished = false;
          break;

        case 'CLOSED':
          current.isHandledByCS = false;
          current.isFinished = true;
          break;
      }

      if (previousCS != current.isHandledByCS ||
          previousFinished != current.isFinished) {
        _serverCsCount = null;
        _serverAiCount = null;
      }

      // =====================================
      // SIMPAN RIWAYAT CHAT
      // =====================================
      current.messages
        ..clear()
        ..addAll(mapped);

      debugPrint(
        'Riwayat chat berhasil dimuat: '
        '${mapped.length} pesan',
      );
    } catch (e) {
      _messageErrors[id] = describeError(e);

      debugPrint('Detail chat gagal: ${e.runtimeType}');
    } finally {
      _loadingMessages.remove(id);

      notifyListeners();
    }
  }

  // =============================================
  // MENCARI PERCAKAPAN BERDASARKAN ID
  // =============================================
  Conversation? findById(String id) {
    for (final c in _conversations) {
      if (c.id == id) {
        return c;
      }
    }

    return null;
  }

  // =============================================
  // MENCARI PERCAKAPAN BERDASARKAN NOMOR
  // =============================================
  Conversation? findByPhone(String phone) {
    for (final c in _conversations) {
      if (c.phone.trim() == phone.trim()) {
        return c;
      }
    }

    return null;
  }

  // =============================================
  // TAMBAH KONTAK LOKAL
  // =============================================
  Conversation addConversation({
    required String phone,
    required String message,
    String company = '',
    String purpose = '',
    String name = 'Belum tersedia',
  }) {
    final cleanPhone = phone.trim();

    final existing = findByPhone(cleanPhone);

    if (existing != null) {
      return existing;
    }

    final time = _currentTime();

    final conv = Conversation(
      id: 'local:$cleanPhone',
      phone: cleanPhone,
      name: name,
      company: company,
      purpose: purpose,
      lastMessage: message,
      lastTime: time,
      isLocalOnly: true,
      messages: [
        {
          'sender': 'System',
          'text': 'Kontak lokal; belum terhubung ke server',
          'time': time,
        },
      ],
    );

    _conversations.insert(0, conv);

    notifyListeners();

    return conv;
  }

  // =============================================
  // VALIDASI PERCAKAPAN SERVER
  // =============================================
  Conversation _requireServerConversation(String id) {
    final conv = findById(id);

    if (conv == null) {
      throw StateError('Percakapan tidak ditemukan.');
    }

    if (conv.isLocalOnly) {
      throw StateError('Kontak lokal belum terhubung ke server.');
    }

    return conv;
  }

  // =============================================
  // MENJALANKAN TINDAKAN
  // =============================================
  Future<void> _performAction(
    String id,
    Future<void> Function(Conversation) action,
  ) async {
    if (!_busyConversations.add(id)) {
      throw StateError('Tindakan masih diproses.');
    }

    notifyListeners();

    try {
      await action(_requireServerConversation(id));
    } finally {
      _busyConversations.remove(id);

      notifyListeners();
    }
  }

  // =============================================
  // AMBIL ALIH PERCAKAPAN
  // =============================================
  Future<void> takeOver(String id) => _performAction(id, (conv) async {
    if (conv.isFinished || conv.isHandledByCS) {
      throw StateError('Status percakapan tidak sesuai.');
    }

    await ChatService.takeOver(id);

    final current = findById(id) ?? conv;

    current.isHandledByCS = true;

    _serverCsCount = null;
    _serverAiCount = null;

    await fetchConversationMessages(id);
    await fetchAllConversations();
  });

  // =============================================
  // KEMBALIKAN KE AI
  // =============================================
  Future<void> returnToAI(String id) => _performAction(id, (conv) async {
    if (conv.isFinished || !conv.isHandledByCS) {
      throw StateError('Status percakapan tidak sesuai.');
    }

    await ChatService.release(id);

    final current = findById(id) ?? conv;

    current.isHandledByCS = false;

    _serverCsCount = null;
    _serverAiCount = null;

    await fetchConversationMessages(id);
    await fetchAllConversations();
  });

  // =============================================
  // SELESAIKAN PERCAKAPAN
  // =============================================
  Future<void> finishConversation(String id) =>
      _performAction(id, (conv) async {
        if (conv.isFinished) {
          throw StateError('Percakapan sudah selesai.');
        }

        await ChatService.close(id);

        final current = findById(id) ?? conv;

        current.isFinished = true;
        current.isHandledByCS = false;

        _serverCsCount = null;
        _serverAiCount = null;

        await fetchConversationMessages(id);
        await fetchAllConversations();
      });

  // =============================================
  // KIRIM PESAN
  // =============================================
  Future<void> sendMessage({
    required String id,
    required String text,
    required String sender,
  }) => _performAction(id, (conv) async {
    if (conv.isFinished || !conv.isHandledByCS) {
      throw StateError('Percakapan belum dapat dibalas.');
    }

    if (text.trim().isEmpty) {
      throw StateError('Pesan masih kosong.');
    }

    await ChatService.sendMessage(id, text.trim());

    // Muat kembali pesan asli dari backend
    await fetchConversationMessages(id);

    // Perbarui daftar Inbox
    await fetchAllConversations();
  });

  // =============================================
  // WAKTU SEKARANG
  // =============================================
  String _currentTime() {
    return _formatTime(DateTime.now().toIso8601String());
  }
}
