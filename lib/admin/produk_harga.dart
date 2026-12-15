import 'dart:async';

import 'package:flutter/material.dart';

import '../services/produk_harga_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

class ProdukHargaPage extends StatefulWidget {
  const ProdukHargaPage({super.key});

  @override
  State<ProdukHargaPage> createState() => _ProdukHargaPageState();
}

class _ProdukHargaPageState extends State<ProdukHargaPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  Timer? _refreshTimer;

  bool _loading = false;
  bool _editing = false;

  String _query = '';

  String? _catalogError;
  String? _salesError;

  List<ProdukData>? _catalog;
  List<ProdukData>? _salesProducts;

  bool get _busy => _loading || _editing;

  bool get _canEditCatalog =>
      !_busy && _catalogError == null && _catalog != null;

  bool get _canEditSales =>
      !_busy && _salesError == null && _salesProducts != null;

  // ==========================================
  // INITIAL LOAD
  // ==========================================

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 2, vsync: this);

    loadProducts();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted ||
          _busy ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      loadProducts();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tabController.dispose();

    super.dispose();
  }

  // ==========================================
  // HELPER DATA
  // ==========================================

  String _text(dynamic value, [String fallback = '—']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  int? _id(dynamic value) {
    return int.tryParse(value?.toString() ?? '');
  }

  List<ProdukData> _list(dynamic value) {
    if (value is! List) return [];

    return value.whereType<Map>().map((item) {
      return Map<String, dynamic>.from(item);
    }).toList();
  }

  List<String> _strings(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<String>()
        .where((item) => item.trim().isNotEmpty)
        .toList();
  }

  List<String> _splitLines(dynamic value) {
    return _text(value, '')
        .split('\n')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  String _money(dynamic value) {
    final number = num.tryParse(value?.toString() ?? '');

    if (number == null || !number.isFinite) {
      return '—';
    }

    final formatted = number
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

    return 'Rp $formatted';
  }

  bool _matches(dynamic value) {
    return _text(value, '').toLowerCase().contains(_query.trim().toLowerCase());
  }

  bool _matchesProduct(ProdukData product) {
    return _matches(product['title']) ||
        _matches(product['description']) ||
        _matches(product['category']) ||
        _matches(product['badge']);
  }

  String _error(Object error) {
    return ConversationStore.describeError(error);
  }

  void _notify(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ==========================================
  // LOAD KATALOG DAN PRODUK SALES
  // ==========================================

  Future<void> _loadCatalog() async {
    try {
      final result = await ProdukHargaService.fetchCatalog();

      if (!mounted) return;

      setState(() {
        _catalog = result;
        _catalogError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _catalogError = _error(error);
      });
    }
  }

  Future<void> _loadSalesProducts() async {
    try {
      final result = await ProdukHargaService.fetchSalesProducts();

      if (!mounted) return;

      setState(() {
        _salesProducts = result;
        _salesError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _salesError = _error(error);
      });
    }
  }

  Future<void> loadProducts() async {
    if (!mounted || _loading) return;

    setState(() => _loading = true);

    try {
      await Future.wait<void>([_loadCatalog(), _loadSalesProducts()]);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // ==========================================
  // HELPER WIDGET
  // ==========================================

  Widget _card(Widget child) {
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),

      child: child,
    );
  }

  Widget _primaryButton(String label, VoidCallback? onPressed) {
    return ElevatedButton(
      onPressed: onPressed,

      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        visualDensity: VisualDensity.compact,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),

      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _outlinedButton(String label, VoidCallback? onPressed) {
    return OutlinedButton(
      onPressed: onPressed,

      style: OutlinedButton.styleFrom(
        foregroundColor: primaryColor,
        visualDensity: VisualDensity.compact,

        side: BorderSide(color: Colors.grey.shade300),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),

      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _empty(String message) {
    return Padding(
      padding: const EdgeInsets.all(24),

      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,

          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
        ),
      ),
    );
  }

  Widget _loadingWidget() {
    return const Padding(
      padding: EdgeInsets.all(25),

      child: Center(child: CircularProgressIndicator(color: primaryColor)),
    );
  }

  Widget _errorBox(String message, {required bool hasOldData}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            message,
            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),

          if (hasOldData)
            const Padding(
              padding: EdgeInsets.only(top: 6),

              child: Text(
                'Menampilkan data terakhir yang berhasil dimuat.',
                style: TextStyle(fontSize: 11),
              ),
            ),

          TextButton(
            onPressed: _busy ? null : loadProducts,
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  Widget _status(dynamic value) {
    final active = value == true;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

      decoration: BoxDecoration(
        color: active ? const Color(0xFFE5F4F1) : Colors.grey.shade200,

        borderRadius: BorderRadius.circular(6),
      ),

      child: Text(
        value == null
            ? '—'
            : active
            ? 'Aktif'
            : 'Nonaktif',

        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,

          color: active ? primaryColor : Colors.grey.shade700,
        ),
      ),
    );
  }

  Widget _badge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

      decoration: BoxDecoration(
        color: const Color(0xFFE5F4F1),
        borderRadius: BorderRadius.circular(6),
      ),

      child: Text(
        label,

        style: const TextStyle(fontSize: 10, color: primaryColor),
      ),
    );
  }

  Widget _detailText(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),

          const SizedBox(height: 4),

          SelectableText(_text(value), style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Expanded(
            child: Text(
              label,

              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,

              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // BUILD HALAMAN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,

          child: TabBar(
            controller: _tabController,
            labelColor: primaryColor,
            unselectedLabelColor: Colors.grey,
            indicatorColor: primaryColor,

            indicatorSize: TabBarIndicatorSize.tab,

            labelStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),

            tabs: const [
              Tab(text: 'Katalog AI'),
              Tab(text: 'Paket & Harga'),
            ],
          ),
        ),

        if (_busy)
          const LinearProgressIndicator(color: primaryColor, minHeight: 2),

        // PENCARIAN BERLAKU UNTUK KEDUA TAB
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),

          child: TextField(
            textInputAction: TextInputAction.search,

            onChanged: (value) {
              setState(() => _query = value);
            },

            decoration: InputDecoration(
              hintText: 'Cari produk atau kategori...',
              hintStyle: const TextStyle(fontSize: 12),

              prefixIcon: const Icon(Icons.search, color: primaryColor),

              filled: true,
              fillColor: Colors.white,

              isDense: true,

              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),

              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),

              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),

                borderSide: const BorderSide(color: primaryColor),
              ),
            ),
          ),
        ),

        Expanded(
          child: TabBarView(
            controller: _tabController,

            children: [_buildKatalogAiTab(), _buildPaketHargaTab()],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 1: KATALOG AI
  // ==========================================

  Widget _buildKatalogAiTab() {
    final categories = _catalog ?? [];

    final filtered = categories.where((category) {
      return _matches(category['name']) ||
          _matches(category['tagline']) ||
          _list(category['products']).any(_matchesProduct);
    }).toList();

    final totalProducts = categories.fold<int>(
      0,
      (total, category) => total + _list(category['products']).length,
    );

    return RefreshIndicator(
      color: primaryColor,
      onRefresh: loadProducts,

      child: ListView(
        key: const PageStorageKey('katalog-ai'),

        physics: const AlwaysScrollableScrollPhysics(),

        padding: const EdgeInsets.all(16),

        children: [
          Text(
            'Katalog ini menjadi sumber jawaban asisten AI '
            'mengenai produk perusahaan.',

            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const Text(
                      'Lini Produk',

                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      _catalog == null
                          ? '—'
                          : '${categories.length} lini '
                                '• $totalProducts produk',

                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              _primaryButton(
                '+ Lini Produk',
                _canEditCatalog ? () => _showCategoryForm() : null,
              ),
            ],
          ),

          const SizedBox(height: 14),

          if (_catalogError != null)
            _errorBox(_catalogError!, hasOldData: _catalog != null),

          if (_catalog == null && _loading)
            _loadingWidget()
          else if (_catalog != null)
            if (filtered.isEmpty)
              _card(
                _empty(
                  _query.trim().isEmpty
                      ? 'Belum ada lini produk.'
                      : 'Produk atau kategori tidak ditemukan.',
                ),
              )
            else
              ...filtered.map(_buildCategoryCard),
        ],
      ),
    );
  }

  // ==========================================
  // CARD LINI PRODUK
  // ==========================================

  Widget _buildCategoryCard(ProdukData category) {
    final allProducts = _list(category['products']);

    final products = _matches(category['name']) || _matches(category['tagline'])
        ? allProducts
        : allProducts.where(_matchesProduct).toList();

    return _card(
      ExpansionTile(
        key: PageStorageKey(
          'category-${category['id']}-'
          '${_query.trim().isNotEmpty}',
        ),

        initiallyExpanded: _query.trim().isNotEmpty,

        shape: const Border(),
        collapsedShape: const Border(),

        iconColor: primaryColor,
        collapsedIconColor: Colors.grey,

        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),

        childrenPadding: EdgeInsets.zero,

        leading: Container(
          width: 40,
          height: 40,

          decoration: BoxDecoration(
            color: const Color(0xFFE5F4F1),
            borderRadius: BorderRadius.circular(9),
          ),

          child: const Icon(
            Icons.inventory_2_outlined,
            color: primaryColor,
            size: 21,
          ),
        ),

        title: Text(
          _text(category['name']),

          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),

        subtitle: Text(
          '${allProducts.length} produk'
          '${category['is_active'] == false ? ' • Nonaktif' : ''}',

          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),

        children: [
          const Divider(height: 1),

          Padding(
            padding: const EdgeInsets.all(14),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                if (_text(category['tagline'], '').isNotEmpty)
                  Text(
                    _text(category['tagline']),

                    style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                  ),

                const SizedBox(height: 6),

                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 7,
                        runSpacing: 5,

                        children: [
                          _primaryButton(
                            '+ Produk',
                            _canEditCatalog
                                ? () => _showProductForm(category)
                                : null,
                          ),

                          _outlinedButton(
                            'Ubah lini',
                            _canEditCatalog
                                ? () => _showCategoryForm(category: category)
                                : null,
                          ),
                        ],
                      ),
                    ),

                    PopupMenuButton<String>(
                      tooltip: 'Pilihan lini',

                      onSelected: (value) {
                        if (value == 'detail') {
                          _showCategoryDetail(category);
                        } else if (value == 'delete') {
                          _deleteCategory(category);
                        }
                      },

                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'detail',
                          child: Text('Detail lini'),
                        ),

                        PopupMenuItem(
                          value: 'delete',
                          enabled: _canEditCatalog,

                          child: const Text(
                            'Hapus lini',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (products.isEmpty)
            _empty('Belum ada produk pada lini ini.')
          else
            ...products.map(
              (product) => _buildCatalogProduct(category, product),
            ),
        ],
      ),
    );
  }

  // ==========================================
  // ITEM PRODUK KATALOG
  // ==========================================

  Widget _buildCatalogProduct(ProdukData category, ProdukData product) {
    final specs = _strings(product['specs']);
    final badge = _text(product['badge'], '');

    return Column(
      children: [
        const Divider(height: 1),

        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 5,
          ),

          onTap: () => _showProductDetail(product),

          title: Text(
            _text(product['title']),

            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),

          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  _text(product['description']),

                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),

                const SizedBox(height: 7),

                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,

                  children: [
                    _status(product['is_active']),

                    if (badge.isNotEmpty) _badge(badge),

                    Text(
                      '${specs.length} spesifikasi',

                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          trailing: PopupMenuButton<String>(
            enabled: _canEditCatalog,
            tooltip: 'Pilihan produk',

            onSelected: (value) {
              if (value == 'edit') {
                _showProductForm(category, product: product);
              } else if (value == 'delete') {
                _deleteProduct(product);
              }
            },

            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Ubah')),

              PopupMenuItem(
                value: 'delete',

                child: Text('Hapus', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 2: PAKET DAN HARGA
  // ==========================================

  Widget _buildPaketHargaTab() {
    final allProducts = _salesProducts ?? [];

    final products = allProducts.where(_matchesProduct).toList();

    return RefreshIndicator(
      color: primaryColor,
      onRefresh: loadProducts,

      child: ListView(
        key: const PageStorageKey('paket-harga'),

        physics: const AlwaysScrollableScrollPhysics(),

        padding: const EdgeInsets.all(16),

        children: [
          Text(
            'Paket dan harga internal untuk tim sales. '
            'Harga tidak ditampilkan kepada asisten pelanggan.',

            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'Daftar Produk',

                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),

              Text(
                _salesProducts == null
                    ? '—'
                    : _query.trim().isEmpty
                    ? '${allProducts.length} produk'
                    : '${products.length} dari '
                          '${allProducts.length} produk',

                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),

          const SizedBox(height: 12),

          if (_salesError != null)
            _errorBox(_salesError!, hasOldData: _salesProducts != null),

          if (_salesProducts == null && _loading)
            _loadingWidget()
          else if (_salesProducts != null)
            if (products.isEmpty)
              _card(_empty('Tidak ada produk yang ditemukan.'))
            else
              ...products.map(_buildPriceCard),
        ],
      ),
    );
  }

  // ==========================================
  // CARD PRODUK DAN PAKET
  // ==========================================

  Widget _buildPriceCard(ProdukData product) {
    final rawPackages = product['packages'];
    final packages = _list(rawPackages);

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 8),

            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,

              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        _text(product['title']),

                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        _text(product['category']),

                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                PopupMenuButton<String>(
                  enabled: _canEditSales,
                  tooltip: 'Pilihan produk sales',

                  onSelected: (_) {
                    _showSalesProductForm(product);
                  },

                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Ubah produk')),
                  ],
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),

            child: Row(
              children: [
                Expanded(
                  child: Text(
                    rawPackages is! List
                        ? 'Informasi paket belum tersedia'
                        : packages.isEmpty
                        ? 'Belum ada paket'
                        : '${packages.length} paket',

                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),

                const SizedBox(width: 8),

                _primaryButton(
                  '+ Paket',

                  _canEditSales ? () => _showPackageForm(product) : null,
                ),
              ],
            ),
          ),

          if (packages.isNotEmpty)
            ExpansionTile(
              key: PageStorageKey('packages-${product['id']}'),

              shape: const Border(),
              collapsedShape: const Border(),

              iconColor: primaryColor,

              title: const Text(
                'Lihat paket dan harga',

                style: TextStyle(
                  color: primaryColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),

              children: packages.map((package) {
                return _buildPackageItem(product, package);
              }).toList(),
            ),
        ],
      ),
    );
  }

  // ==========================================
  // ITEM PAKET HARGA
  // ==========================================

  Widget _buildPackageItem(ProdukData product, ProdukData package) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: const Color(0xFFF5F7F7),
        borderRadius: BorderRadius.circular(8),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _text(package['name']),

                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              PopupMenuButton<String>(
                enabled: _canEditSales,

                onSelected: (value) {
                  if (value == 'edit') {
                    _showPackageForm(product, package: package);
                  } else if (value == 'deactivate') {
                    _deactivatePackage(package);
                  }
                },

                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Ubah paket')),

                  if (package['is_active'] != false)
                    const PopupMenuItem(
                      value: 'deactivate',

                      child: Text(
                        'Nonaktifkan',

                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                ],
              ),
            ],
          ),

          Wrap(
            spacing: 6,
            runSpacing: 6,

            children: [
              if (_text(package['tier'], '').isNotEmpty)
                _badge(_text(package['tier'])),

              if (package['is_active'] != null) _status(package['is_active']),
            ],
          ),

          const Divider(height: 20),

          _summaryRow('Harga bulanan', _money(package['monthly_price'])),

          _summaryRow('Harga tahunan', _money(package['annual_price'])),

          _summaryRow('Sekali bayar', _money(package['one_time_price'])),

          _summaryRow('Implementasi', _money(package['implementation_fee'])),
        ],
      ),
    );
  }

  // ==========================================
  // DETAIL LINI PRODUK
  // ==========================================

  Future<void> _showCategoryDetail(ProdukData category) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: Text(_text(category['name'])),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  _status(category['is_active']),

                  const SizedBox(height: 14),

                  _detailText('Tagline', category['tagline']),

                  _detailText('Deskripsi', category['description']),

                  const Text(
                    'Fitur lini produk',

                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 8),

                  Wrap(
                    spacing: 6,
                    runSpacing: 6,

                    children: _strings(category['chips']).map(_badge).toList(),
                  ),
                ],
              ),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // DETAIL PRODUK KATALOG
  // ==========================================

  Future<void> _showProductDetail(ProdukData product) async {
    if (!mounted) return;

    final specs = _strings(product['specs']);
    final badge = _text(product['badge'], '');

    await showDialog<void>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: Text(_text(product['title'])),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,

                    children: [
                      _status(product['is_active']),

                      if (badge.isNotEmpty) _badge(badge),
                    ],
                  ),

                  const SizedBox(height: 16),

                  _detailText('Deskripsi produk', product['description']),

                  const Divider(),

                  Text(
                    'Spesifikasi (${specs.length})',

                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  if (specs.isEmpty)
                    _empty('Belum ada spesifikasi.')
                  else
                    ...specs.map(
                      (spec) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),

                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [
                            const Icon(
                              Icons.check_circle_outline,
                              color: primaryColor,
                              size: 17,
                            ),

                            const SizedBox(width: 8),

                            Expanded(
                              child: Text(
                                spec,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // HELPER FORM
  // ==========================================

  Future<ProdukData?> _showForm({
    required String title,
    required Map<String, String> fields,
    required Set<String> requiredFields,
    ProdukData? initialData,
    Set<String> multilineFields = const {},
    Set<String> moneyFields = const {},
    Set<String> lineListFields = const {},
    bool? initialActive,
    String? subtitle,
  }) async {
    if (!mounted) return null;

    final formKey = GlobalKey<FormState>();

    final values = <String, String>{};

    for (final key in fields.keys) {
      final initialValue = initialData?[key];

      values[key] = lineListFields.contains(key)
          ? _strings(initialValue).join('\n')
          : _text(initialValue, '');
    }

    bool? active = initialActive;

    return showDialog<ProdukData>(
      context: context,

      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            return AlertDialog(
              title: Text(title),

              content: SizedBox(
                width: double.maxFinite,

                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,

                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),

                            child: Text(
                              subtitle,

                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 12,
                              ),
                            ),
                          ),

                        ...fields.entries.map((field) {
                          final key = field.key;
                          final isMoney = moneyFields.contains(key);

                          final multiline =
                              multilineFields.contains(key) ||
                              lineListFields.contains(key);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 13),

                            child: TextFormField(
                              initialValue: values[key],

                              keyboardType: isMoney
                                  ? const TextInputType.numberWithOptions(
                                      decimal: true,
                                    )
                                  : multiline
                                  ? TextInputType.multiline
                                  : TextInputType.text,

                              minLines: multiline ? 3 : 1,
                              maxLines: multiline ? 6 : 1,

                              decoration: InputDecoration(
                                labelText: field.value,

                                hintText: isMoney
                                    ? 'Contoh: 500000'
                                    : lineListFields.contains(key)
                                    ? 'Satu item per baris'
                                    : null,

                                alignLabelWithHint: multiline,

                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),

                                contentPadding: const EdgeInsets.all(12),
                              ),

                              onChanged: (value) {
                                values[key] = value;
                              },

                              validator: (value) {
                                final text = value?.trim() ?? '';

                                if (requiredFields.contains(key) &&
                                    text.isEmpty) {
                                  return 'Wajib diisi';
                                }

                                if (isMoney && text.isNotEmpty) {
                                  final number = double.tryParse(text);

                                  if (number == null ||
                                      !number.isFinite ||
                                      number < 0) {
                                    return 'Nominal tidak valid';
                                  }
                                }

                                return null;
                              },
                            ),
                          );
                        }),

                        if (active != null)
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,

                            title: const Text(
                              'Status aktif',
                              style: TextStyle(fontSize: 13),
                            ),

                            value: active ?? false,
                            activeThumbColor: primaryColor,

                            onChanged: (value) {
                              updateDialog(() {
                                active = value;
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),

                _primaryButton('Simpan', () {
                  if (!formKey.currentState!.validate()) {
                    return;
                  }

                  final result = <String, dynamic>{'is_active': ?active};

                  for (final entry in values.entries) {
                    final key = entry.key;
                    final value = entry.value.trim();

                    if (moneyFields.contains(key)) {
                      if (value.isNotEmpty) {
                        result[key] = double.parse(value);
                      }
                    } else if (lineListFields.contains(key)) {
                      result[key] = _splitLines(value);
                    } else {
                      result[key] = value;
                    }
                  }

                  Navigator.pop(ctx, result);
                }),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================
  // TAMBAH DAN UBAH LINI PRODUK
  // ==========================================

  Future<void> _showCategoryForm({ProdukData? category}) async {
    await _perform(() async {
      final isEdit = category != null;
      final categoryId = _id(category?['id']);

      if (isEdit && categoryId == null) {
        throw StateError('ID lini tidak tersedia.');
      }

      final data = await _showForm(
        title: isEdit ? 'Ubah Lini Produk' : 'Tambah Lini Produk',

        fields: const {
          'name': 'Nama lini produk',
          'tagline': 'Tagline',
          'description': 'Deskripsi',
          'chips': 'Fitur / tag lini',
        },

        requiredFields: const {'name'},

        multilineFields: const {'description'},

        lineListFields: const {'chips'},

        initialData: category,

        initialActive: category?['is_active'] is bool
            ? category!['is_active'] as bool
            : true,
      );

      if (!mounted || data == null) return false;

      if (isEdit) {
        await ProdukHargaService.updateCategory(categoryId!, data);
      } else {
        await ProdukHargaService.createCategory(data);
      }

      return true;
    });
  }

  // ==========================================
  // TAMBAH DAN UBAH PRODUK KATALOG
  // ==========================================

  Future<void> _showProductForm(
    ProdukData category, {
    ProdukData? product,
  }) async {
    await _perform(() async {
      final categoryId = _id(category['id']);
      final productId = _id(product?['id']);

      final isEdit = product != null;

      if (categoryId == null || (isEdit && productId == null)) {
        throw StateError('ID produk atau kategori tidak tersedia.');
      }

      final data = await _showForm(
        title: isEdit ? 'Ubah Produk' : 'Tambah Produk',

        subtitle: 'Lini produk: ${_text(category['name'])}',

        fields: const {
          'title': 'Nama produk',
          'badge': 'Label (opsional)',
          'description': 'Deskripsi produk',
          'specs': 'Spesifikasi produk',
        },

        requiredFields: const {'title'},

        multilineFields: const {'description'},

        lineListFields: const {'specs'},

        initialData: product,

        initialActive: product?['is_active'] is bool
            ? product!['is_active'] as bool
            : true,
      );

      if (!mounted || data == null) return false;

      data['category_id'] = categoryId;

      if (isEdit) {
        await ProdukHargaService.updateProduct(productId!, data);
      } else {
        await ProdukHargaService.createProduct(data);
      }

      return true;
    });
  }

  // ==========================================
  // UBAH PRODUK SALES
  // ==========================================

  Future<void> _showSalesProductForm(ProdukData product) async {
    await _perform(() async {
      final productId = _id(product['id']);

      if (productId == null) {
        throw StateError('ID produk tidak tersedia.');
      }

      final data = await _showForm(
        title: 'Ubah Produk Sales',

        subtitle: 'Kategori: ${_text(product['category'])}',

        fields: const {
          'title': 'Nama produk',
          'badge': 'Label',
          'description': 'Deskripsi produk',
          'code': 'Kode produk',
          'value_proposition': 'Keunggulan produk',
        },

        requiredFields: const {'title'},

        multilineFields: const {'description', 'value_proposition'},

        initialData: product,
      );

      if (!mounted || data == null) return false;

      // HANYA KIRIM FIELD YANG BERUBAH
      data.removeWhere((key, value) {
        return _text(product[key], '') == _text(value, '');
      });

      if (data.isEmpty) return false;

      await ProdukHargaService.updateSalesProduct(productId, data);

      return true;
    });
  }

  // ==========================================
  // TAMBAH DAN UBAH PAKET HARGA
  // ==========================================

  Future<void> _showPackageForm(
    ProdukData product, {
    ProdukData? package,
  }) async {
    await _perform(() async {
      final productId = _id(product['id']);
      final packageId = _id(package?['id']);

      final isEdit = package != null;

      if (productId == null || (isEdit && packageId == null)) {
        throw StateError('ID produk atau paket tidak tersedia.');
      }

      final data = await _showForm(
        title: isEdit ? 'Ubah Paket' : 'Tambah Paket',

        subtitle:
            '${_text(product['title'])}\n\n'
            'Masukkan harga dalam rupiah tanpa pemisah '
            'ribuan. Isi 0 apabila jenis biaya tidak berlaku.',

        fields: const {
          'name': 'Nama paket',
          'tier': 'Tier / tingkatan',
          'monthly_price': 'Harga bulanan',
          'annual_price': 'Harga tahunan',
          'one_time_price': 'Harga sekali bayar',
          'implementation_fee': 'Biaya implementasi',
        },

        requiredFields: const {
          'name',
          'monthly_price',
          'annual_price',
          'one_time_price',
          'implementation_fee',
        },

        moneyFields: const {
          'monthly_price',
          'annual_price',
          'one_time_price',
          'implementation_fee',
        },

        initialData: package,
      );

      if (!mounted || data == null) return false;

      if (isEdit) {
        await ProdukHargaService.updatePackage(packageId!, data);
      } else {
        await ProdukHargaService.createPackage(productId, data);
      }

      return true;
    });
  }

  // ==========================================
  // KONFIRMASI PENGHAPUSAN
  // ==========================================

  Future<bool> _confirm({
    required String title,
    required String message,
    required String actionLabel,
  }) async {
    if (!mounted) return false;

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: Text(title),

          content: Text(message),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx, false);
              },

              child: const Text('Batal'),
            ),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),

              onPressed: () {
                Navigator.pop(ctx, true);
              },

              child: Text(actionLabel),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  // ==========================================
  // HAPUS LINI
  // ==========================================

  Future<void> _deleteCategory(ProdukData category) async {
    await _perform(() async {
      final id = _id(category['id']);

      if (id == null) {
        throw StateError('ID lini tidak tersedia.');
      }

      final rawProducts = category['products'];

      // MENCEGAH PENGHAPUSAN LINI YANG MASIH
      // MEMILIKI PRODUK
      if (rawProducts is! List || rawProducts.isNotEmpty) {
        _notify(
          'Lini masih memiliki produk atau daftar '
          'produknya belum diketahui. Penghapusan dibatalkan.',
        );

        return false;
      }

      final confirmed = await _confirm(
        title: 'Hapus Lini Produk',

        message:
            'Hapus lini ${_text(category['name'])}?\n\n'
            'Perubahan akan disimpan pada server PilarCare.',

        actionLabel: 'Hapus',
      );

      if (!mounted || !confirmed) return false;

      await ProdukHargaService.deleteCategory(id);

      return true;
    });
  }

  // ==========================================
  // HAPUS PRODUK
  // ==========================================

  Future<void> _deleteProduct(ProdukData product) async {
    await _perform(() async {
      final id = _id(product['id']);

      if (id == null) {
        throw StateError('ID produk tidak tersedia.');
      }

      final confirmed = await _confirm(
        title: 'Hapus Produk',

        message:
            'Hapus ${_text(product['title'])} dari katalog?\n\n'
            'Tindakan ini dapat memengaruhi katalog '
            'asisten AI dan data produk terkait.',

        actionLabel: 'Hapus',
      );

      if (!mounted || !confirmed) return false;

      await ProdukHargaService.deleteProduct(id);

      return true;
    });
  }

  // ==========================================
  // NONAKTIFKAN PAKET
  // ==========================================

  Future<void> _deactivatePackage(ProdukData package) async {
    await _perform(() async {
      final id = _id(package['id']);

      if (id == null) {
        throw StateError('ID paket tidak tersedia.');
      }

      final confirmed = await _confirm(
        title: 'Nonaktifkan Paket',

        message:
            'Nonaktifkan paket ${_text(package['name'])}?\n\n'
            'Perubahan akan disimpan pada server PilarCare.',

        actionLabel: 'Nonaktifkan',
      );

      if (!mounted || !confirmed) return false;

      await ProdukHargaService.deactivatePackage(id);

      return true;
    });
  }

  // ==========================================
  // SIMPAN, REFRESH, DAN ERROR HANDLING
  // ==========================================

  Future<void> _perform(Future<bool> Function() operation) async {
    if (!mounted || _busy) return;

    setState(() => _editing = true);

    try {
      final changed = await operation();

      if (!mounted || !changed) return;

      _notify('Perubahan berhasil diproses.');

      // REFRESH KEDUA TAB
      await loadProducts();
    } catch (error) {
      if (!mounted) return;

      _notify(
        'Perubahan belum dapat dikonfirmasi: '
        '${_error(error)}. '
        'Periksa data sebelum mencoba kembali.',
      );
    } finally {
      if (mounted) {
        setState(() => _editing = false);
      }
    }
  }
}
