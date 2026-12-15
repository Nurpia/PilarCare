import 'package:flutter/foundation.dart';

import 'api_service.dart';

class LaporanPenjualanService {
  static const String _sales = '/api/v1/crm/sales';

  // ==========================================
  // HELPER RESPONSE
  // ==========================================

  static Map<String, dynamic> asMap(dynamic data) {
    if (data is! Map) {
      throw const FormatException('Format respons API tidak sesuai.');
    }

    return Map<String, dynamic>.from(data);
  }

  // ==========================================
  // DASHBOARD CEO
  // ==========================================

  static Future<Map<String, dynamic>> fetchCeoDashboard({
    String? from,
    String? to,
  }) async {
    final data = asMap(
      await ApiService.get(
        '$_sales/dashboards/ceo',
        queryParams: {'from': ?from, 'to': ?to},
      ),
    );

    if (kDebugMode) {
      debugPrint('LAPORAN CEO: Berhasil mengambil data');
    }

    return data;
  }

  // ==========================================
  // DASHBOARD MARKETING
  // ==========================================

  static Future<Map<String, dynamic>> fetchMarketingDashboard({
    String? from,
    String? to,
  }) async {
    final data = asMap(
      await ApiService.get(
        '$_sales/dashboards/marketing',
        queryParams: {'from': ?from, 'to': ?to},
      ),
    );

    if (kDebugMode) {
      debugPrint(
        'LAPORAN MARKETING: '
        'leads=${data['leads_new']}, '
        'campaigns=${data['campaigns']}',
      );
    }

    return data;
  }

  // ==========================================
  // DASHBOARD SALES
  // ==========================================

  static Future<Map<String, dynamic>> fetchSalesDashboard({
    int? userId,
    String? from,
    String? to,
  }) async {
    final data = asMap(
      await ApiService.get(
        '$_sales/dashboards/sales',
        queryParams: {'user_id': ?userId?.toString(), 'from': ?from, 'to': ?to},
      ),
    );

    if (kDebugMode) {
      debugPrint(
        'LAPORAN SALES: '
        'open=${data['open_deals']}, '
        'won=${data['won_deals']}, '
        'stale=${data['stale_deals']}',
      );
    }

    return data;
  }
}
