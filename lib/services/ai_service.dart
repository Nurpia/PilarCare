import 'api_service.dart';

class AiService {
  static const String _basePath = '/api/v1/crm/sales/ai';

  // TIMEOUT KHUSUS PROSES AI
  static const Duration _aiTimeout = Duration(seconds: 90);

  // =====================================
  // HELPER: MAP RESPONSE
  // =====================================

  static Map<String, dynamic> asMap(dynamic data) {
    if (data is! Map) {
      throw const FormatException('Format respons API tidak sesuai.');
    }

    return Map<String, dynamic>.from(data);
  }

  // =====================================
  // HELPER: LIST RESPONSE
  // =====================================

  static List<Map<String, dynamic>> asList(dynamic data) {
    if (data is Map) {
      data =
          data['items'] ??
          data['actions'] ??
          data['recommendations'] ??
          data['drafts'];
    }

    if (data is! List || data.any((item) => item is! Map)) {
      throw const FormatException('Format daftar API tidak sesuai.');
    }

    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  // =====================================
  // BRIEF HARIAN
  // =====================================

  static Future<Map<String, dynamic>> fetchDailyBrief() async {
    return asMap(await ApiService.get('$_basePath/daily-brief'));
  }

  // =====================================
  // NEXT ACTIONS
  // =====================================

  static Future<List<Map<String, dynamic>>> fetchNextActions() async {
    return asList(
      await ApiService.get(
        '$_basePath/next-actions',
        queryParams: {'limit': '10'},
      ),
    );
  }

  // =====================================
  // TANYA ASISTEN AI
  // TIMEOUT 90 DETIK
  // =====================================

  static Future<Map<String, dynamic>> askAi(String query) async {
    final question = query.trim();

    if (question.isEmpty) {
      throw ArgumentError('Pertanyaan tidak boleh kosong.');
    }

    final response = await ApiService.post('$_basePath/ask', {
      'question': question,
    }, timeout: _aiTimeout);

    // Mengembalikan seluruh respons asli API:
    // answer, confidence, sources,
    // tool_calls, dan latency_ms.
    return asMap(response);
  }

  // =====================================
  // DAFTAR DRAFT DAN REKOMENDASI
  // =====================================

  static Future<List<Map<String, dynamic>>> fetchRecommendations({
    String? status,
  }) async {
    return asList(
      await ApiService.get(
        '$_basePath/recommendations',
        queryParams: {'status': ?status},
      ),
    );
  }

  // =====================================
  // DAFTAR PERUSAHAAN UNTUK FORM DRAFT
  // =====================================

  static Future<List<Map<String, dynamic>>> fetchCompanies({
    String query = '',
  }) async {
    return asList(
      await ApiService.get(
        '/api/v1/crm/companies',
        queryParams: {
          'limit': '30',
          if (query.trim().isNotEmpty) 'query': query.trim(),
        },
      ),
    );
  }

  // =====================================
  // DAFTAR DEAL UNTUK FORM DRAFT
  // =====================================

  static Future<List<Map<String, dynamic>>> fetchDeals({int? companyId}) async {
    return asList(
      await ApiService.get(
        '/api/v1/crm/sales/deals',
        queryParams: {
          'limit': '50',
          if (companyId != null) 'company_id': companyId.toString(),
        },
      ),
    );
  }

  // =====================================
  // BUAT DRAFT PESAN
  // TIMEOUT 90 DETIK
  // =====================================

  static Future<Map<String, dynamic>> createDraft({
    required String kind,
    dynamic companyId,
    dynamic dealId,
    required String goal,
  }) async {
    if (goal.trim().isEmpty) {
      throw ArgumentError('Tujuan draft tidak boleh kosong.');
    }

    return asMap(
      await ApiService.post('$_basePath/drafts', {
        'kind': kind,
        'company_id': ?companyId,
        'deal_id': ?dealId,
        'goal': goal.trim(),
      }, timeout: _aiTimeout),
    );
  }

  // =====================================
  // SETUJUI ATAU TOLAK DRAFT
  // =====================================

  static Future<Map<String, dynamic>> reviewRecommendation({
    required int recommendationId,
    required String status,
    String? notes,
  }) async {
    return asMap(
      await ApiService.post(
        '$_basePath/recommendations/'
        '$recommendationId/review',
        {'status': status, 'notes': ?notes},
      ),
    );
  }

  // =====================================
  // TANDAI TERKIRIM
  // =====================================

  static Future<Map<String, dynamic>> markRecommendationSent({
    required int recommendationId,
    bool sent = true,
  }) async {
    return asMap(
      await ApiService.post(
        '$_basePath/recommendations/'
        '$recommendationId/sent',
        {'sent': sent},
      ),
    );
  }

  // =====================================
  // DETAIL PERUSAHAAN
  // =====================================

  static Future<Map<String, dynamic>> fetchCompanyDetail(int companyId) async {
    return asMap(await ApiService.get('/api/v1/crm/companies/$companyId'));
  }

  // =====================================
  // UBAH NOMOR KONTAK PERUSAHAAN
  // =====================================

  static Future<Map<String, dynamic>> updateCompanyContact({
    required int companyId,
    int? contactId,
    required String name,
    required String phone,
    required String whatsapp,
  }) async {
    return asMap(
      await ApiService.patch(
        '/api/v1/crm/companies/'
        '$companyId/contact-phone',
        {
          'contact_id': ?contactId,
          'name': name.trim(),
          'phone': phone.trim(),
          'whatsapp': whatsapp.trim(),
        },
      ),
    );
  }

  // =====================================
  // PEMBUATAN DRAFT MASSAL
  // JANGAN DIPANGGIL OTOMATIS
  // KETIKA HALAMAN DIBUKA
  // =====================================

  static Future<List<dynamic>> fetchBulkDrafts({String? productLine}) async {
    return asList(
      await ApiService.post('$_basePath/drafts/bulk', {
        'product_line': ?productLine,
        'limit': 20,
        'channel': 'draft_whatsapp',
      }, timeout: _aiTimeout),
    );
  }
}
