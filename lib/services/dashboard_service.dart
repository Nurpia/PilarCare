import 'api_service.dart';

// =============================================
// DASHBOARD SERVICE — ADMIN & CRM
// =============================================
class DashboardService {
  // DASHBOARD CEO
  static Future<Map<String, dynamic>> fetchCeoDashboard() async {
    try {
      final data = await ApiService.get('/api/v1/crm/sales/dashboards/ceo');

      if (data is Map<String, dynamic>) {
        return data;
      }

      return {};
    } catch (_) {
      return {};
    }
  }

  // DASHBOARD MARKETING
  static Future<Map<String, dynamic>> fetchMarketingDashboard() async {
    try {
      final data = await ApiService.get(
        '/api/v1/crm/sales/dashboards/marketing',
      );

      if (data is Map<String, dynamic>) {
        return data;
      }

      return {};
    } catch (_) {
      return {};
    }
  }

  // DASHBOARD SALES
  static Future<Map<String, dynamic>> fetchSalesDashboard() async {
    try {
      final data = await ApiService.get('/api/v1/crm/sales/dashboards/sales');

      if (data is Map<String, dynamic>) {
        return data;
      }

      return {};
    } catch (_) {
      return {};
    }
  }
}

// =============================================
// ANALYTICS DASHBOARD SERVICE
// LAPORAN & ANALITIK PILARCARE
// =============================================
class AnalyticsDashboardService {
  static const String _basePath = '/api/v1/analytics';

  // =============================================
  // MENGAMBIL DATA LAPORAN & ANALITIK
  // =============================================
  static Future<Map<String, dynamic>> getOverview({
    required String from,
    required String to,
  }) async {
    final data = await ApiService.get(
      '$_basePath/overview',
      queryParams: {'from': from, 'to': to},
    );

    if (data is! Map) {
      throw const FormatException('Format data analitik tidak sesuai.');
    }

    return Map<String, dynamic>.from(data);
  }

  // =============================================
  // MENGUNDUH LAPORAN CSV
  // =============================================
  static Future<String> exportCsv({
    required String from,
    required String to,
  }) async {
    final data = await ApiService.get(
      '$_basePath/export.csv',
      queryParams: {'from': from, 'to': to},
    );

    if (data is String && data.trim().isNotEmpty) {
      return data;
    }

    throw const FormatException('Format laporan CSV tidak sesuai.');
  }
}
