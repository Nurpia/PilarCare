import 'package:flutter/foundation.dart';

import 'api_service.dart';

typedef ProdukData = Map<String, dynamic>;

class ProdukHargaService {
  static const String _admin = '/api/v1/admin';
  static const String _sales = '/api/v1/crm/sales';

  // ==========================================
  // HELPER RESPONSE
  // ==========================================

  static List<ProdukData> asList(dynamic data) {
    if (data is! List || data.any((item) => item is! Map)) {
      throw const FormatException('Format daftar API tidak sesuai.');
    }

    return data.map((item) {
      return Map<String, dynamic>.from(item as Map);
    }).toList();
  }

  // ==========================================
  // GET KATALOG AI
  // ==========================================

  static Future<List<ProdukData>> fetchCatalog() async {
    final data = asList(await ApiService.get('$_admin/catalog'));

    final totalProducts = data.fold<int>(0, (total, category) {
      final products = category['products'];

      return total + (products is List ? products.length : 0);
    });

    if (kDebugMode) {
      debugPrint(
        'KATALOG AI: ${data.length} lini, '
        '$totalProducts produk',
      );
    }

    return data;
  }

  // ==========================================
  // GET PRODUK SALES DAN PAKET
  // ==========================================

  static Future<List<ProdukData>> fetchSalesProducts() async {
    final data = asList(await ApiService.get('$_sales/products'));

    if (kDebugMode) {
      debugPrint('PAKET & HARGA: ${data.length} produk');
    }

    return data;
  }

  // ==========================================
  // TAMBAH LINI PRODUK
  // ==========================================

  static Future<void> createCategory(ProdukData data) async {
    await ApiService.post('$_admin/categories', data);
  }

  // ==========================================
  // UBAH LINI PRODUK
  // ==========================================

  static Future<void> updateCategory(int categoryId, ProdukData data) async {
    await ApiService.put('$_admin/categories/$categoryId', data);
  }

  // ==========================================
  // HAPUS LINI PRODUK
  // ==========================================

  static Future<void> deleteCategory(int categoryId) async {
    await ApiService.delete('$_admin/categories/$categoryId');
  }

  // ==========================================
  // TAMBAH PRODUK KATALOG
  // ==========================================

  static Future<void> createProduct(ProdukData data) async {
    await ApiService.post('$_admin/products', data);
  }

  // ==========================================
  // UBAH PRODUK KATALOG
  // ==========================================

  static Future<void> updateProduct(int productId, ProdukData data) async {
    await ApiService.put('$_admin/products/$productId', data);
  }

  // ==========================================
  // HAPUS PRODUK KATALOG
  // ==========================================

  static Future<void> deleteProduct(int productId) async {
    await ApiService.delete('$_admin/products/$productId');
  }

  // ==========================================
  // UBAH PRODUK SALES
  // ==========================================

  static Future<void> updateSalesProduct(int productId, ProdukData data) async {
    await ApiService.patch('$_sales/products/$productId', data);
  }

  // ==========================================
  // TAMBAH PAKET
  // ==========================================

  static Future<void> createPackage(int productId, ProdukData data) async {
    await ApiService.post('$_sales/products/$productId/packages', data);
  }

  // ==========================================
  // UBAH PAKET
  // ==========================================

  static Future<void> updatePackage(int packageId, ProdukData data) async {
    await ApiService.patch('$_sales/packages/$packageId', data);
  }

  // ==========================================
  // NONAKTIFKAN PAKET
  // ==========================================

  static Future<void> deactivatePackage(int packageId) async {
    await ApiService.delete('$_sales/packages/$packageId');
  }
}
