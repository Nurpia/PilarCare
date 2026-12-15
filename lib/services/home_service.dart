import 'api_service.dart';

class HomeService {
  static Map<String, dynamic> object(dynamic data, String name) {
    if (data is! Map) {
      throw FormatException('Format $name tidak sesuai.');
    }

    return Map<String, dynamic>.from(data);
  }

  static List<Map<String, dynamic>> records(dynamic data, String name) {
    if (data is! List || data.any((item) => item is! Map)) {
      throw FormatException('Format $name tidak sesuai.');
    }

    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  // RINGKASAN HARI INI
  static Future<Map<String, dynamic>> fetchMobileHome() async {
    return object(await ApiService.get('/api/v1/mobile/home'), 'Mobile Home');
  }

  // INFO PERUSAHAAN
  static Future<List<Map<String, dynamic>>> fetchCompanyInfo() async {
    return records(
      await ApiService.get('/api/v1/admin/info'),
      'Info perusahaan',
    );
  }

  // JUMLAH PROSPEK SESUAI WEBSITE
  static Future<Map<String, dynamic>> fetchLeadCounts() async {
    final data = object(
      await ApiService.get('/api/v1/leads', queryParams: {'limit': '1'}),
      'Prospek',
    );

    return object(data['counts'], 'Jumlah prospek');
  }

  // DETAIL DEAL
  static Future<Map<String, dynamic>> fetchDeal(int id) async {
    return object(
      await ApiService.get('/api/v1/mobile/deals/$id'),
      'Detail deal',
    );
  }

  // PIPELINE DAN TAHAP
  static Future<List<Map<String, dynamic>>> fetchPipelines() async {
    return records(
      await ApiService.get('/api/v1/crm/sales/pipelines'),
      'Pipeline',
    );
  }

  // PRODUK
  static Future<List<Map<String, dynamic>>> fetchProducts() async {
    return records(
      await ApiService.get('/api/v1/crm/sales/products'),
      'Produk',
    );
  }

  // PAKET PRODUK
  static Future<List<Map<String, dynamic>>> fetchPackages(int productId) async {
    return records(
      await ApiService.get('/api/v1/crm/sales/products/$productId/packages'),
      'Paket',
    );
  }

  // SALES OWNER
  static Future<List<Map<String, dynamic>>> fetchUsers() async {
    return records(
      await ApiService.get('/api/v1/crm/sales/users'),
      'Sales owner',
    );
  }

  // AMBIL DEAL
  static Future<void> assignDeal(int id, int userId) async {
    await ApiService.patch('/api/v1/crm/sales/deals/$id/assign', {
      'user_id': userId,
    });
  }

  // UBAH DEAL
  static Future<void> updateDeal(int id, Map<String, dynamic> body) async {
    await ApiService.patch('/api/v1/mobile/deals/$id', body);
  }

  // PINDAH TAHAP
  static Future<void> moveStage(
    int id,
    int stageId, {
    String? lostReason,
  }) async {
    await ApiService.post('/api/v1/mobile/deals/$id/stage', {
      'stage_id': stageId,
      'lost_reason': ?lostReason,
    });
  }

  // TAMBAH AKTIVITAS
  static Future<void> addActivity(Map<String, dynamic> body) async {
    await ApiService.post('/api/v1/mobile/tasks', body);
  }

  // SELESAIKAN AKTIVITAS
  static Future<void> completeActivity(int id, String outcome) async {
    final query = Uri(queryParameters: {'outcome': outcome}).query;

    await ApiService.patch(
      '/api/v1/mobile/tasks/$id/complete?$query',
      <String, dynamic>{},
    );
  }

  // TAMBAH LINE ITEM
  static Future<void> addLineItem(int dealId, Map<String, dynamic> body) async {
    await ApiService.post('/api/v1/crm/sales/deals/$dealId/line-items', body);
  }

  // UBAH LINE ITEM
  static Future<void> updateLineItem(
    int itemId,
    Map<String, dynamic> body,
  ) async {
    await ApiService.patch('/api/v1/crm/sales/line-items/$itemId', body);
  }

  // HAPUS LINE ITEM
  static Future<void> deleteLineItem(int itemId) async {
    await ApiService.delete('/api/v1/crm/sales/line-items/$itemId');
  }
}
