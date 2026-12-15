import 'package:flutter/foundation.dart';

import 'api_service.dart';

class KampanyeService {
  static const String _sales = '/api/v1/crm/sales';
  static const String _campaigns = '$_sales/campaigns';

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
  // DAFTAR KAMPANYE
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchCampaigns({
    String? status,
  }) async {
    final data = asList(
      await ApiService.get(_campaigns, queryParams: {'status_filter': ?status}),
    );

    if (kDebugMode) {
      debugPrint('CAMPAIGNS: ${data.length} data');
    }

    return data;
  }

  // ==========================================
  // STATISTIK KAMPANYE
  // ==========================================

  static Future<Map<String, dynamic>> fetchMarketingDashboard() async {
    final data = asMap(await ApiService.get('$_sales/dashboards/marketing'));

    if (kDebugMode) {
      debugPrint(
        'CAMPAIGN SUMMARY: '
        'campaigns=${data['campaigns']}, '
        'members=${data['campaign_members']}, '
        'revenue=${data['campaign_revenue']}',
      );
    }

    return data;
  }

  // ==========================================
  // DETAIL KAMPANYE
  // ==========================================

  static Future<Map<String, dynamic>> fetchCampaignDetail(
    int campaignId,
  ) async {
    return asMap(await ApiService.get('$_campaigns/$campaignId'));
  }

  // ==========================================
  // DAFTAR PRODUK
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchProducts() async {
    final data = asList(await ApiService.get('$_sales/products'));

    return data.where((item) {
      return item['is_active'] == true && item['id'] != null;
    }).toList();
  }

  // ==========================================
  // DAFTAR PERUSAHAAN
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchCompanies({
    String? query,
    int limit = 30,
  }) async {
    return asList(
      await ApiService.get(
        '/api/v1/crm/companies',
        queryParams: {
          'limit': limit.toString(),

          if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
        },
      ),
    );
  }

  // ==========================================
  // TAMBAH KAMPANYE
  // ==========================================

  static Future<dynamic> createCampaign({
    required String name,
    int? productId,
    required String segment,
    required String message,
  }) async {
    return ApiService.post(_campaigns, {
      'name': name.trim(),
      'product_id': ?productId,
      'segment': segment.trim(),
      'status': 'draft',
      'channel': 'whatsapp',
      'message': message.trim(),
    });
  }

  // ==========================================
  // EDIT KAMPANYE
  // ==========================================

  static Future<dynamic> updateCampaign({
    required int campaignId,
    required Map<String, dynamic> data,
  }) async {
    return ApiService.patch('$_campaigns/$campaignId', data);
  }

  // ==========================================
  // TAMBAH ANGGOTA
  // ==========================================

  static Future<dynamic> addMember({
    required int campaignId,
    required int companyId,
    int? contactId,
    int? leadId,
    String? notes,
  }) async {
    return ApiService.post('$_campaigns/$campaignId/members', {
      'company_id': companyId,
      'contact_id': ?contactId,
      'lead_id': ?leadId,
      'status': 'planned',
      'notes': ?notes,
    });
  }

  // ==========================================
  // EDIT ANGGOTA
  // ==========================================

  static Future<dynamic> updateMember({
    required int campaignId,
    required int memberId,
    required Map<String, dynamic> data,
  }) async {
    return ApiService.patch('$_campaigns/$campaignId/members/$memberId', data);
  }
}
