import 'api_service.dart';

class PeluangService {
  static const String _crm = '/api/v1/crm';
  static const String _sales = '$_crm/sales';
  static const String _deals = '$_sales/deals';
  static const String _leads = '$_crm/leads';

  // ==========================================
  // HELPER RESPONSE
  // ==========================================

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

    return data.map((item) {
      return Map<String, dynamic>.from(item as Map);
    }).toList();
  }

  // ==========================================
  // DAFTAR PELUANG
  // ==========================================

  static Future<Map<String, dynamic>> fetchDeals({
    int? pipelineId,
    int? stageId,
    int? cursor,
    int limit = 30,
    String? status,
    String? productLine,
    bool mine = false,
  }) async {
    return asMap(
      await ApiService.get(
        _deals,
        queryParams: {
          'limit': limit.toString(),

          if (cursor != null) 'cursor': cursor.toString(),

          if (pipelineId != null) 'pipeline_id': pipelineId.toString(),

          if (stageId != null) 'stage_id': stageId.toString(),

          if (status != null && status.isNotEmpty) 'status': status,

          if (productLine != null && productLine.isNotEmpty)
            'product_line': productLine,

          if (mine) 'mine': 'true',
        },
      ),
    );
  }

  // ==========================================
  // DAFTAR PIPELINE DAN TAHAPAN
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchPipelines() async {
    return asList(
      await ApiService.get(
        '$_sales/pipelines',
        queryParams: {'include_inactive': 'false'},
      ),
    );
  }

  // ==========================================
  // STATISTIK DAFTAR PELUANG
  // ==========================================

  static Future<Map<String, dynamic>> fetchDealReport() async {
    return asMap(await ApiService.get('$_sales/reports/deals'));
  }

  // ==========================================
  // PELUANG PERLU DITINDAK
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchStaleDeals({
    int days = 14,
  }) async {
    return asList(
      await ApiService.get(
        '$_deals/stale',
        queryParams: {'days': days.toString()},
      ),
    );
  }

  // ==========================================
  // DETAIL PELUANG
  // ==========================================

  static Future<Map<String, dynamic>> fetchDealDetail(int dealId) async {
    return asMap(await ApiService.get('$_deals/$dealId'));
  }

  // ==========================================
  // TAMBAH PELUANG
  // ==========================================

  static Future<Map<String, dynamic>> createDeal({
    required String name,
    required int companyId,
    required int pipelineId,
    required int stageId,
    int? contactId,
    int? leadId,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Nama peluang wajib diisi.');
    }

    return asMap(
      await ApiService.post(_deals, {
        'name': name.trim(),
        'company_id': companyId,
        'pipeline_id': pipelineId,
        'stage_id': stageId,

        'contact_id': ?contactId,

        'lead_id': ?leadId,
      }),
    );
  }

  // ==========================================
  // UPDATE PELUANG
  // ==========================================

  static Future<Map<String, dynamic>> updateDeal({
    required int dealId,
    required Map<String, dynamic> data,
  }) async {
    return asMap(await ApiService.patch('$_deals/$dealId', data));
  }

  // ==========================================
  // PINDAH TAHAP PELUANG
  // ==========================================

  static Future<Map<String, dynamic>> moveDealStage({
    required int dealId,
    required int stageId,
    String? note,
    String? lostReason,
  }) async {
    return asMap(
      await ApiService.post('$_deals/$dealId/stage', {
        'stage_id': stageId,

        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),

        if (lostReason != null && lostReason.trim().isNotEmpty)
          'lost_reason': lostReason.trim(),
      }),
    );
  }

  // ==========================================
  // STATISTIK ALUR PER TAHAP
  // ==========================================

  static Future<Map<String, dynamic>> fetchPipelineReport() async {
    return asMap(await ApiService.get('$_crm/reports/pipeline'));
  }

  // ==========================================
  // DAFTAR LEAD CRM
  // ==========================================

  static Future<Map<String, dynamic>> fetchLeads({
    String? stage,
    String? productLine,
    int? companyId,
    int? minScore,
    int? cursor,
    int limit = 30,
  }) async {
    return asMap(
      await ApiService.get(
        _leads,
        queryParams: {
          'limit': limit.toString(),

          if (cursor != null) 'cursor': cursor.toString(),

          if (stage != null && stage.isNotEmpty) 'stage': stage,

          if (productLine != null && productLine.isNotEmpty)
            'product_line': productLine,

          if (companyId != null) 'company_id': companyId.toString(),

          if (minScore != null) 'min_score': minScore.toString(),
        },
      ),
    );
  }

  // ==========================================
  // DETAIL LEAD CRM
  // ==========================================

  static Future<Map<String, dynamic>> fetchLeadDetail(int leadId) async {
    return asMap(await ApiService.get('$_leads/$leadId'));
  }

  // ==========================================
  // UBAH TAHAP LEAD
  // ==========================================

  static Future<Map<String, dynamic>> updateLeadStage({
    required int leadId,
    required String stage,
  }) async {
    return asMap(await ApiService.patch('$_leads/$leadId', {'stage': stage}));
  }

  // ==========================================
  // KONVERSI LEAD MENJADI DEAL
  // ==========================================

  static Future<Map<String, dynamic>> convertLead({required int leadId}) async {
    return asMap(await ApiService.post('$_sales/leads/$leadId/convert', {}));
  }

  // ==========================================
  // CARI PERUSAHAAN
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchCompanies({
    String? query,
    int limit = 30,
    int? cursor,
  }) async {
    return asList(
      await ApiService.get(
        '$_crm/companies',
        queryParams: {
          'limit': limit.toString(),

          if (cursor != null) 'cursor': cursor.toString(),

          if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
        },
      ),
    );
  }

  // ==========================================
  // RINGKASAN CHAT PERUSAHAAN
  // ==========================================

  static Future<Map<String, dynamic>> fetchCompanyChatSummary(
    List<int> companyIds,
  ) async {
    if (companyIds.isEmpty) return {};

    return asMap(
      await ApiService.post('$_crm/companies/chat-summary', {
        'company_ids': companyIds,
      }),
    );
  }
}
