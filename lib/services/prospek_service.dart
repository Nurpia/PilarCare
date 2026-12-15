import 'api_service.dart';

class ProspekService {
  static const String _companies = '/api/v1/crm/companies';
  static const String _leads = '/api/v1/leads';
  static const String _crm = '/api/v1/crm';

  static const Duration _longTimeout = Duration(seconds: 90);

  // =====================================
  // HELPER RESPONSE
  // =====================================

  static Map<String, dynamic> asMap(dynamic data) {
    if (data is! Map) {
      throw const FormatException('Format respons API tidak sesuai.');
    }

    return Map<String, dynamic>.from(data);
  }

  static List<Map<String, dynamic>> asList(dynamic data) {
    if (data is! List || data.any((item) => item is! Map)) {
      throw const FormatException('Format daftar API tidak sesuai.');
    }

    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  // =====================================
  // DAFTAR PERUSAHAAN
  // =====================================

  static Future<List<Map<String, dynamic>>> fetchCompanies({
    String? query,
    String? productLine,
    int? cursor,
    int limit = 30,
  }) async {
    return asList(
      await ApiService.get(
        _companies,
        queryParams: {
          'limit': limit.toString(),
          if (cursor != null) 'cursor': cursor.toString(),
          if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
          if (productLine != null && productLine.isNotEmpty)
            'product_line': productLine,
        },
      ),
    );
  }

  // =====================================
  // RINGKASAN CHAT TERAKHIR
  // =====================================

  static Future<Map<String, dynamic>> fetchCompanyChatSummary(
    List<int> companyIds,
  ) async {
    if (companyIds.isEmpty) return {};

    return asMap(
      await ApiService.post('$_companies/chat-summary', {
        'company_ids': companyIds,
      }),
    );
  }

  // =====================================
  // DETAIL PERUSAHAAN
  // =====================================

  static Future<Map<String, dynamic>> fetchCompanyDetail(int companyId) async {
    return asMap(await ApiService.get('$_companies/$companyId'));
  }

  // =====================================
  // CHAT PERUSAHAAN
  // =====================================

  static Future<List<Map<String, dynamic>>> fetchCompanyChat(
    int companyId, {
    int limit = 3,
  }) async {
    return asList(
      await ApiService.get(
        '$_companies/$companyId/chat',
        queryParams: {'limit': limit.toString()},
      ),
    );
  }

  // =====================================
  // TAMBAH PERUSAHAAN
  // =====================================

  static Future<Map<String, dynamic>> createCompany({
    required String name,
    required String city,
    required String industry,
    required String productLine,
    String? website,
    String? domain,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Nama perusahaan tidak boleh kosong.');
    }

    return asMap(
      await ApiService.post(_companies, {
        'name': name.trim(),
        'city': city.trim(),
        'industry': industry.trim(),
        'product_line': productLine,
        if (website != null && website.trim().isNotEmpty)
          'website': website.trim(),
        if (domain != null && domain.trim().isNotEmpty) 'domain': domain.trim(),
      }),
    );
  }

  // =====================================
  // DAFTAR PROSPEK MASUK
  // =====================================

  static Future<Map<String, dynamic>> fetchLeads({
    String? status,
    int? cursor,
    int limit = 30,
  }) async {
    return asMap(
      await ApiService.get(
        _leads,
        queryParams: {
          'limit': limit.toString(),
          if (cursor != null) 'cursor': cursor.toString(),
          if (status != null && status.isNotEmpty) 'status': status,
        },
      ),
    );
  }

  // =====================================
  // UPDATE STATUS PROSPEK
  // =====================================

  static Future<dynamic> updateLead({
    required int leadId,
    required Map<String, dynamic> data,
  }) async {
    return ApiService.patch('$_leads/$leadId', data);
  }

  // =====================================
  // IMPOR CSV
  // =====================================

  static Future<dynamic> importCsv(String csv) async {
    if (csv.trim().isEmpty) {
      throw ArgumentError('File CSV tidak boleh kosong.');
    }

    return ApiService.post('$_crm/sales/leads/import', {
      'csv': csv,
      'source': 'csv',
    }, timeout: _longTimeout);
  }

  // =====================================
  // CARI PROSPEK BARU
  // =====================================

  static Future<Map<String, dynamic>> createSearchRun({
    required String query,
    Map<String, dynamic> params = const {},
  }) async {
    if (query.trim().isEmpty) {
      throw ArgumentError('Kriteria pencarian tidak boleh kosong.');
    }

    return asMap(
      await ApiService.post('$_crm/search-runs', {
        'query': query.trim(),
        'params': params,
      }, timeout: _longTimeout),
    );
  }

  // =====================================
  // PERIKSA STATUS RISET
  // =====================================

  static Future<Map<String, dynamic>> fetchSearchRun(int runId) async {
    return asMap(await ApiService.get('$_crm/search-runs/$runId'));
  }
}
