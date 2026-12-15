import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/laporan_penjualan_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

// ==========================================
// HALAMAN LAPORAN PENJUALAN
// ==========================================

class LaporanPenjualanPage extends StatefulWidget {
  const LaporanPenjualanPage({super.key});

  @override
  State<LaporanPenjualanPage> createState() => _LaporanPenjualanPageState();
}

class _LaporanPenjualanPageState extends State<LaporanPenjualanPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  Timer? _refreshTimer;

  bool isLoading = false;

  // DATA CEO, MARKETING, DAN SALES
  final Map<String, Map<String, dynamic>> _data = {};

  // ERROR MASING-MASING TAB
  final Map<String, String> _errors = {};

  Map<String, dynamic> get ceoData => _data['ceo'] ?? {};

  Map<String, dynamic> get marketingData => _data['marketing'] ?? {};

  Map<String, dynamic> get salesData => _data['sales'] ?? {};

  // ==========================================
  // INITIAL LOAD DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 3, vsync: this);

    loadDashboardData();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted ||
          isLoading ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      loadDashboardData();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tabController.dispose();

    super.dispose();
  }

  // ==========================================
  // LOAD DATA MASING-MASING DASHBOARD
  // ==========================================

  Future<void> _loadSection(
    String key,
    Future<Map<String, dynamic>> Function() request,
  ) async {
    try {
      final result = await request();

      if (!mounted) return;

      setState(() {
        _data[key] = result;
        _errors.remove(key);
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errors[key] = ConversationStore.describeError(error);
      });
    }
  }

  // ==========================================
  // LOAD SELURUH DASHBOARD
  // ==========================================

  Future<void> loadDashboardData() async {
    if (!mounted || isLoading) return;

    setState(() {
      isLoading = true;
    });

    try {
      await Future.wait<void>([
        // CEO
        _loadSection('ceo', LaporanPenjualanService.fetchCeoDashboard),

        // MARKETING
        _loadSection(
          'marketing',
          LaporanPenjualanService.fetchMarketingDashboard,
        ),

        // SALES
        _loadSection('sales', LaporanPenjualanService.fetchSalesDashboard),
      ]);
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // HELPER DATA
  // ==========================================

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return {};
  }

  String _text(dynamic value, [String fallback = '—']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  num? _number(dynamic value) {
    final number = value is num ? value : num.tryParse(value?.toString() ?? '');

    if (number == null || !number.isFinite) {
      return null;
    }

    return number;
  }

  String _count(dynamic value) {
    final number = _number(value);

    if (number == null) return '—';

    return number
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  }

  String _money(dynamic value) {
    if (_number(value) == null) return '—';

    return 'Rp ${_count(value)}';
  }

  String _decimal(dynamic value) {
    final number = _number(value);

    if (number == null) return '—';

    if (number % 1 == 0) {
      return _count(number);
    }

    return number.toStringAsFixed(1).replaceAll('.', ',');
  }

  String _days(dynamic value) {
    if (_number(value) == null) {
      return '—';
    }

    return '${_decimal(value)} hari';
  }

  String _percent(dynamic value) {
    final number = _number(value);

    if (number == null) return '—';

    return '${_decimal(number)}%';
  }

  // ==========================================
  // KONVERSI WON / CLOSED
  // ==========================================

  String _conversionRate(Map<String, dynamic> pipeline) {
    final won = _number(pipeline['won_deals']);

    final lost = _number(pipeline['lost_deals']);

    if (won == null || lost == null || won < 0 || lost < 0) {
      return '—';
    }

    final closed = won + lost;

    if (closed <= 0) {
      return '—';
    }

    return _percent(won / closed * 100);
  }

  // ==========================================
  // TARGET PROGRESS
  // ==========================================

  double? _targetProgress() {
    final target = _number(salesData['target_amount']);

    final actual = _number(salesData['won_value']);

    if (target == null || actual == null || target <= 0) {
      return null;
    }

    return (actual / target).toDouble();
  }

  // ==========================================
  // FORMAT TANGGAL
  // ==========================================

  String _formatDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();

    if (date == null) return '—';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return '${date.day} '
        '${months[date.month - 1]} '
        '${date.year}';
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
            unselectedLabelColor: Colors.grey.shade600,

            indicatorColor: primaryColor,

            indicatorSize: TabBarIndicatorSize.tab,

            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),

            unselectedLabelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.normal,
            ),

            tabs: const [
              Tab(text: 'CEO'),
              Tab(text: 'Marketing'),
              Tab(text: 'Sales'),
            ],
          ),
        ),

        // LOADING
        if (isLoading)
          const LinearProgressIndicator(color: primaryColor, minHeight: 2),

        Expanded(
          child: TabBarView(
            controller: _tabController,

            children: [_buildCeoTab(), _buildMarketingTab(), _buildSalesTab()],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // HELPER PAGE SCROLL
  // ==========================================

  Widget _pageScroll({
    required String keyName,
    required String subtitle,
    required List<Widget> children,
  }) {
    final error = _errors[keyName];

    final initialLoading = isLoading && !_data.containsKey(keyName);

    return RefreshIndicator(
      color: primaryColor,
      onRefresh: loadDashboardData,

      child: ListView(
        key: PageStorageKey(keyName),

        physics: const AlwaysScrollableScrollPhysics(),

        padding: const EdgeInsets.all(16),

        children: [
          Text(
            subtitle,

            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 16),

          // ERROR MASING-MASING TAB
          if (error != null)
            _errorBox(error, hasOldData: _data.containsKey(keyName)),

          // LOADING AWAL
          if (initialLoading)
            const Padding(
              padding: EdgeInsets.all(30),

              child: Center(
                child: CircularProgressIndicator(color: primaryColor),
              ),
            )
          else
            ...children,

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ==========================================
  // ERROR BOX
  // ==========================================

  Widget _errorBox(String message, {required bool hasOldData}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: Colors.red.shade50,

        borderRadius: BorderRadius.circular(8),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.red, size: 18),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  'Gagal memuat data',

                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            message,

            style: const TextStyle(fontSize: 12, color: Colors.red),
          ),

          if (hasOldData)
            const Padding(
              padding: EdgeInsets.only(top: 8),

              child: Text(
                'Data terakhir yang berhasil dimuat '
                'masih ditampilkan.',

                style: TextStyle(fontSize: 11),
              ),
            ),

          TextButton(
            onPressed: isLoading ? null : loadDashboardData,

            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // KARTU METRIK
  // ==========================================

  Widget _metric({
    required String title,
    required String value,
    required String detail,
  }) {
    return Container(
      width: double.infinity,

      constraints: const BoxConstraints(minHeight: 130),

      clipBehavior: Clip.antiAlias,

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(9),

        border: Border.all(color: Colors.grey.shade200),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),

            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          // GARIS HIJAU DI ATAS KARTU
          Container(height: 3, color: primaryColor),

          Padding(
            padding: const EdgeInsets.all(13),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  title,

                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),

                const SizedBox(height: 9),

                // NILAI METRIK
                Text(
                  value,

                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF252525),
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  detail,

                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // GRID RESPONSIVE
  // ==========================================

  Widget _metricGrid(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;

        final columns = constraints.maxWidth >= 850
            ? 4
            : constraints.maxWidth >= 280
            ? 2
            : 1;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,

          children: children.map((child) {
            return SizedBox(width: width, child: child);
          }).toList(),
        );
      },
    );
  }

  // ==========================================
  // HELPER PANEL
  // ==========================================

  Widget _panel({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,

      margin: const EdgeInsets.only(bottom: 16),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(10),

        border: Border.all(color: Colors.grey.shade200),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),

            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Padding(
            padding: const EdgeInsets.all(15),

            child: Text(
              title,

              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF252525),
              ),
            ),
          ),

          Divider(height: 1, color: Colors.grey.shade200),

          ...children,
        ],
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget _empty(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),

      child: Center(
        child: Text(
          message,

          textAlign: TextAlign.center,

          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ),
    );
  }

  // ==========================================
  // BARIS INFORMASI
  // ==========================================

  Widget _summaryRow(String label, String value, {bool showDivider = true}) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),

          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Expanded(
                flex: 3,

                child: Text(
                  label,

                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                flex: 2,

                child: Text(
                  value,

                  textAlign: TextAlign.right,

                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF252525),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (showDivider) Divider(height: 1, color: Colors.grey.shade200),
      ],
    );
  }

  // ==========================================
  // LABEL DATA LAPORAN
  // ==========================================

  String _fieldLabel(String key) {
    const labels = {
      'id': 'ID',
      'name': 'Nama',
      'title': 'Judul',
      'product_id': 'ID produk',
      'product_name': 'Nama produk',
      'product_title': 'Nama produk',
      'product': 'Produk',
      'company_id': 'ID perusahaan',
      'company': 'Perusahaan',
      'company_name': 'Nama perusahaan',
      'owner_id': 'ID pemilik',
      'owner_name': 'Nama sales',
      'user_id': 'ID pengguna',
      'user_name': 'Nama pengguna',
      'reason': 'Alasan',
      'lost_reason': 'Alasan kalah',
      'count': 'Jumlah',
      'deals': 'Jumlah deal',
      'won_deals': 'Deal menang',
      'revenue': 'Revenue',
      'amount': 'Nominal',
      'value': 'Nilai',
      'won_value': 'Nilai menang',
      'one_time_value': 'Nilai sekali bayar',
      'recurring_value': 'Nilai berulang',
      'mrr': 'MRR',
      'arr': 'ARR',
      'status': 'Status',
      'billing_interval': 'Interval pembayaran',
      'next_renewal_at': 'Tanggal perpanjangan',
      'renewal_date': 'Tanggal perpanjangan',
      'created_at': 'Tanggal dibuat',
      'updated_at': 'Terakhir diperbarui',
    };

    final known = labels[key];

    if (known != null) return known;

    final formatted = key.replaceAll('_', ' ');

    if (formatted.isEmpty) return key;

    return formatted[0].toUpperCase() + formatted.substring(1);
  }

  // ==========================================
  // FORMAT NILAI FIELD LAPORAN
  // ==========================================

  String _fieldValue(String key, dynamic value) {
    if (value == null) return '—';

    if (value is Map || value is List) {
      return const JsonEncoder.withIndent('  ').convert(value);
    }

    const moneyFields = {
      'revenue',
      'amount',
      'won_value',
      'one_time_value',
      'recurring_value',
      'mrr',
      'arr',
    };

    const dateFields = {
      'next_renewal_at',
      'renewal_date',
      'created_at',
      'updated_at',
    };

    if (moneyFields.contains(key)) {
      return _money(value);
    }

    if (dateFields.contains(key)) {
      return _formatDate(value);
    }

    if (value is bool) {
      return value ? 'Ya' : 'Tidak';
    }

    return _text(value);
  }

  // ==========================================
  // PANEL DAFTAR DATA DINAMIS
  // ==========================================

  Widget _recordPanel({
    required String title,
    required dynamic data,
    required String emptyMessage,
  }) {
    // FORMAT RESPONS BELUM TERSEDIA
    if (data is! List) {
      return _panel(title: title, children: [_empty('Data belum tersedia.')]);
    }

    // RESPONS API KOSONG
    if (data.isEmpty) {
      return _panel(title: title, children: [_empty(emptyMessage)]);
    }

    // RESPONS API BERISI DATA
    return _panel(
      title: title,

      children: data.asMap().entries.map((entry) {
        final item = entry.value;

        if (item is! Map) {
          return Padding(
            padding: const EdgeInsets.all(15),

            child: Text(_text(item), style: const TextStyle(fontSize: 12)),
          );
        }

        final record = Map<String, dynamic>.from(item);

        final fields = record.entries.toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            ...fields.asMap().entries.map((field) {
              final key = field.value.key;
              final value = field.value.value;

              return _summaryRow(
                _fieldLabel(key),
                _fieldValue(key, value),

                showDivider: field.key < fields.length - 1,
              );
            }),

            if (entry.key < data.length - 1)
              Divider(height: 2, color: Colors.grey.shade300),
          ],
        );
      }).toList(),
    );
  }

  // ==========================================
  // TAB 1: CEO
  // ==========================================

  Widget _buildCeoTab() {
    final pipeline = _map(ceoData['pipeline']);

    final revenue = _map(ceoData['revenue']);

    final sales = _map(ceoData['sales']);

    return _pageScroll(
      keyName: 'ceo',

      subtitle:
          'Dasbor CEO: pipeline, pendapatan berulang, '
          'konversi, produk terbaik, alasan kalah, '
          'dan risiko renewal.',

      children: [
        // ==================================
        // 5 METRIK CEO
        // ==================================

        _metricGrid([
          // MRR
          _metric(
            title: 'MRR',

            value: _money(revenue['mrr']),

            detail: 'ARR ${_money(revenue['arr'])}',
          ),

          // WEIGHTED PIPELINE
          _metric(
            title: 'Weighted pipeline',

            value: _money(pipeline['weighted_pipeline']),

            detail:
                '${_count(pipeline['open_deals'])} '
                'deal terbuka',
          ),

          // WON BULAN INI
          _metric(
            title: 'Won bulan ini',

            value: _money(sales['won_value']),

            detail: '${_count(sales['won_deals'])} deal',
          ),

          // KONVERSI
          _metric(
            title: 'Konversi',

            value: _conversionRate(pipeline),

            detail: 'won / closed',
          ),

          // SIKLUS SALES
          _metric(
            title: 'Siklus sales',

            value: _days(ceoData['cycle_days']),

            detail: 'rata-rata',
          ),
        ]),

        const SizedBox(height: 20),

        // ==================================
        // PRODUK TERBAIK
        // ==================================
        _recordPanel(
          title: 'Produk terbaik',

          data: ceoData['top_products'],

          emptyMessage: 'Belum ada data.',
        ),

        // ==================================
        // ALASAN KALAH
        // ==================================
        _recordPanel(
          title: 'Alasan kalah',

          data: ceoData['lost_reasons'],

          emptyMessage: 'Belum ada deal kalah.',
        ),

        // ==================================
        // REVENUE PER SALES
        // ==================================
        _recordPanel(
          title: 'Revenue per sales',

          data: ceoData['owner_revenue'],

          emptyMessage: 'Belum ada data.',
        ),

        // ==================================
        // RENEWAL DEKAT
        // ==================================
        _recordPanel(
          title: 'Renewal dekat',

          data: ceoData['renewals'],

          emptyMessage: 'Tidak ada renewal dekat.',
        ),
      ],
    );
  }

  // ==========================================
  // TAB 2: MARKETING
  // ==========================================

  Widget _buildMarketingTab() {
    return _pageScroll(
      keyName: 'marketing',

      subtitle:
          'Dasbor marketing: prospek baru, '
          'qualified, kampanye, dan biaya '
          'per qualified.',

      children: [
        // ==================================
        // 5 METRIK MARKETING
        // ==================================

        _metricGrid([
          // PROSPEK BARU
          _metric(
            title: 'Prospek baru',

            value: _count(marketingData['leads_new']),

            detail: 'bulan ini',
          ),

          // QUALIFIED
          _metric(
            title: 'Qualified',

            value: _count(marketingData['qualified']),

            detail: 'siap sales',
          ),

          // MENANG
          _metric(
            title: 'Menang',

            value: _count(marketingData['won']),

            detail: 'lead menjadi won',
          ),

          // REVENUE KAMPANYE
          _metric(
            title: 'Revenue kampanye',

            value: _money(marketingData['campaign_revenue']),

            detail:
                '${_count(marketingData['campaign_members'])} '
                'anggota',
          ),

          // COST PER QUALIFIED
          _metric(
            title: 'Cost / qualified',

            value: _money(marketingData['cost_per_qualified']),

            detail: 'dari budget kampanye',
          ),
        ]),

        const SizedBox(height: 20),

        // ==================================
        // PANEL KAMPANYE
        // ==================================
        _panel(
          title: 'Kampanye',

          children: [
            _summaryRow('Jumlah kampanye', _count(marketingData['campaigns'])),

            _summaryRow(
              'Anggota kampanye',

              _count(marketingData['campaign_members']),
            ),

            _summaryRow(
              'Qualified kampanye',

              _count(marketingData['campaign_qualified']),
            ),

            _summaryRow(
              'Menang kampanye',

              _count(marketingData['campaign_won']),
            ),

            _summaryRow(
              'Budget',

              _money(marketingData['campaign_budget']),

              showDivider: false,
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // TAB 3: SALES
  // ==========================================

  Widget _buildSalesTab() {
    final progress = _targetProgress();

    final targetAmount = _number(salesData['target_amount']);

    return _pageScroll(
      keyName: 'sales',

      subtitle:
          'Dasbor sales: target vs aktual, '
          'pipeline tertimbang, aktivitas, '
          'dan deal yang perlu perhatian.',

      children: [
        // ==================================
        // 5 METRIK SALES
        // ==================================

        _metricGrid([
          // WON BULAN INI
          _metric(
            title: 'Won bulan ini',

            value: _money(salesData['won_value']),

            detail:
                '${_count(salesData['won_deals'])} '
                'deal',
          ),

          // TARGET
          _metric(
            title: 'Target',

            value: _money(salesData['target_amount']),

            detail: targetAmount == null
                ? '—'
                : targetAmount <= 0
                ? 'belum diisi'
                : progress == null
                ? 'capaian belum tersedia'
                : 'capaian '
                      '${_percent(progress * 100)}',
          ),

          // WEIGHTED PIPELINE
          _metric(
            title: 'Weighted pipeline',

            value: _money(salesData['weighted_pipeline']),

            detail:
                '${_count(salesData['open_deals'])} '
                'deal terbuka',
          ),

          // PELUANG TERLANTAR
          _metric(
            title: 'Peluang terlantar',

            value: _count(salesData['stale_deals']),

            detail: 'lama tidak tersentuh',
          ),

          // AKTIVITAS
          _metric(
            title: 'Aktivitas',

            value: _count(salesData['activities']),

            detail:
                '${_count(salesData['due_activities'])} '
                'jatuh tempo',
          ),
        ]),

        const SizedBox(height: 20),

        // ==================================
        // PANEL RINGKASAN
        // ==================================
        _panel(
          title: 'Ringkasan',

          children: [
            // TARGET DEAL
            _summaryRow('Target deal', _count(salesData['target_deals'])),

            // WON DEAL
            _summaryRow('Won deal', _count(salesData['won_deals'])),

            // NILAI WON
            _summaryRow('Nilai won', _money(salesData['won_value'])),

            // PROGRESS TARGET
            _summaryRow(
              'Progress target',
              progress == null ? '—' : _percent(progress * 100),

              showDivider: false,
            ),

            // PROGRESS HANYA MUNCUL
            // JIKA TARGET SUDAH DIISI
            if (progress != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 4, 15, 18),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      '${_money(salesData['won_value'])}'
                      ' / '
                      '${_money(salesData['target_amount'])}',

                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),

                    const SizedBox(height: 10),

                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),

                      child: LinearProgressIndicator(
                        value: progress.clamp(0.0, 1.0).toDouble(),

                        color: primaryColor,

                        backgroundColor: const Color(0xFFE5F4F1),

                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
