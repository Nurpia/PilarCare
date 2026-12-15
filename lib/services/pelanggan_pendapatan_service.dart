import 'package:flutter/foundation.dart';

import 'api_service.dart';

class PelangganPendapatanService {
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

  static List<Map<String, dynamic>> asList(dynamic data) {
    if (data is! List || data.any((item) => item is! Map)) {
      throw const FormatException('Format daftar API tidak sesuai.');
    }

    return data.map((item) {
      return Map<String, dynamic>.from(item as Map);
    }).toList();
  }

  // ==========================================
  // STATISTIK PENDAPATAN
  // ==========================================

  static Future<Map<String, dynamic>> fetchRevenueSummary() async {
    if (kDebugMode) {
      debugPrint('REVENUE: Memulai request API');
    }

    try {
      final response = await ApiService.get('$_sales/revenue/summary');

      final data = asMap(response);

      if (kDebugMode) {
        debugPrint('REVENUE SUMMARY: $data');
      }

      return data;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('REVENUE ERROR: $error');
      }

      rethrow;
    }
  }

  // ==========================================
  // DAFTAR PERPANJANGAN
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchRenewals({
    int days = 30,
  }) async {
    final data = asList(
      await ApiService.get(
        '$_sales/revenue/renewals',
        queryParams: {'days': days.toString()},
      ),
    );

    if (kDebugMode) {
      debugPrint('RENEWALS: ${data.length} data');
    }

    return data;
  }

  // ==========================================
  // DAFTAR LANGGANAN
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchSubscriptions() async {
    final data = asList(await ApiService.get('$_sales/subscriptions'));

    if (kDebugMode) {
      debugPrint('SUBSCRIPTIONS: ${data.length} data');
    }

    return data;
  }

  // ==========================================
  // DAFTAR TARGET
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchTargets() async {
    final data = asList(await ApiService.get('$_sales/targets'));

    if (kDebugMode) {
      debugPrint('TARGETS: ${data.length} data');
    }

    return data;
  }

  // ==========================================
  // DAFTAR PRODUK
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchProducts() async {
    final data = asList(await ApiService.get('$_sales/products'));

    final products = data
        .where((item) => item['is_active'] == true && item['id'] != null)
        .toList();

    if (kDebugMode) {
      debugPrint('PRODUCTS: ${products.length} data aktif');
    }

    return products;
  }

  // ==========================================
  // DAFTAR PENGGUNA
  // ==========================================

  static Future<List<Map<String, dynamic>>> fetchUsers() async {
    final data = asList(await ApiService.get('$_sales/users'));

    final users = data
        .where((item) => item['is_active'] == true && item['id'] != null)
        .toList();

    if (kDebugMode) {
      debugPrint('USERS: ${users.length} data aktif');
    }

    return users;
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
  // TAMBAH LANGGANAN
  // ==========================================

  static Future<dynamic> createSubscription({
    required int companyId,
    required String name,
    required double amount,
    required String billingInterval,
    int? productId,
    int? packageId,
  }) async {
    return ApiService.post('$_sales/subscriptions', {
      'company_id': companyId,
      'name': name.trim(),
      'amount': amount,
      'billing_interval': billingInterval,

      'product_id': ?productId,

      'package_id': ?packageId,
    });
  }

  // ==========================================
  // PERPANJANG LANGGANAN
  // ==========================================

  static Future<dynamic> renewSubscription(int subscriptionId) async {
    return ApiService.post('$_sales/subscriptions/$subscriptionId/renew', {});
  }

  // ==========================================
  // BATALKAN LANGGANAN
  // ==========================================

  static Future<dynamic> cancelSubscription(int subscriptionId) async {
    return ApiService.post('$_sales/subscriptions/$subscriptionId/cancel', {});
  }

  // ==========================================
  // TAMBAH TARGET SALES
  // ==========================================

  static Future<dynamic> createTarget({
    required String periodStart,
    required String periodEnd,
    required double targetAmount,
    required int targetDeals,
    int? userId,
    int? productId,
  }) async {
    return ApiService.post('$_sales/targets', {
      'period_start': periodStart,
      'period_end': periodEnd,
      'target_amount': targetAmount,
      'target_deals': targetDeals,

      'user_id': ?userId,

      'product_id': productId,
    });
  }

  // ==========================================
  // UPDATE TARGET
  // ==========================================

  static Future<dynamic> updateTarget({
    required int targetId,
    required Map<String, dynamic> data,
  }) async {
    return ApiService.patch('$_sales/targets/$targetId', data);
  }
}
