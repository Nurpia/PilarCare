import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/pelanggan_pendapatan_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

class PendapatanPage extends StatefulWidget {
  const PendapatanPage({super.key});

  @override
  State<PendapatanPage> createState() => _PendapatanPageState();
}

class _PendapatanPageState extends State<PendapatanPage> {
  bool isLoading = false;
  bool _saving = false;
  bool _preparing = false;

  Timer? _refreshTimer;

  Map<String, dynamic> revenueSummary = {};

  List<Map<String, dynamic>>? langgananList;
  List<Map<String, dynamic>>? renewalList;
  List<Map<String, dynamic>>? targetList;

  final Map<String, String> _errors = {};

  bool get _busy => _saving || _preparing || isLoading;

  // ==========================================
  // INITIAL LOAD DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    loadRevenueData();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted ||
          _busy ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      loadRevenueData();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();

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

  num? _number(dynamic value) {
    final result = value is num ? value : num.tryParse(value?.toString() ?? '');

    if (result == null || !result.isFinite) {
      return null;
    }

    return result;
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

  String _error(Object error) {
    return ConversationStore.describeError(error);
  }

  String _dateString(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');

    final day = date.day.toString().padLeft(2, '0');

    return '${date.year}-$month-$day';
  }

  DateTime? _validDate(String value) {
    final text = value.trim();

    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      return null;
    }

    final date = DateTime.tryParse(text);

    if (date == null || _dateString(date) != text) {
      return null;
    }

    return date;
  }

  String _formatDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return '—';

    final local = date.toLocal();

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

    return '${local.day} '
        '${months[local.month - 1]} '
        '${local.year}';
  }

  String _statusLabel(dynamic value) {
    switch (_text(value, '').toLowerCase()) {
      case 'active':
        return 'Aktif';

      case 'cancelled':
      case 'canceled':
        return 'Dibatalkan';

      case 'expired':
        return 'Kedaluwarsa';

      case 'pending':
        return 'Menunggu';

      default:
        return _text(value);
    }
  }

  String _intervalLabel(dynamic value) {
    switch (_text(value, '')) {
      case 'monthly':
        return 'Bulanan';

      case 'yearly':
      case 'annual':
        return 'Tahunan';

      default:
        return _text(value);
    }
  }

  void _notify(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ==========================================
  // LOAD DATA PER BAGIAN
  // ==========================================

  Future<void> _loadSection<T>(
    String key,
    Future<T> Function() request,
    void Function(T data) assign,
  ) async {
    try {
      final data = await request();

      if (!mounted) return;

      setState(() {
        assign(data);
        _errors.remove(key);
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errors[key] = _error(error);
      });
    }
  }

  // ==========================================
  // LOAD SELURUH DATA
  // ==========================================

  Future<void> loadRevenueData() async {
    if (!mounted || isLoading) return;

    setState(() {
      isLoading = true;
    });

    try {
      await Future.wait<void>([
        // STATISTIK
        _loadSection<Map<String, dynamic>>(
          'summary',
          PelangganPendapatanService.fetchRevenueSummary,
          (data) {
            revenueSummary = data;
          },
        ),

        // LANGGANAN
        _loadSection<List<Map<String, dynamic>>>(
          'subscriptions',
          PelangganPendapatanService.fetchSubscriptions,
          (data) {
            langgananList = data;
          },
        ),

        // PERPANJANGAN
        _loadSection<List<Map<String, dynamic>>>(
          'renewals',
          () => PelangganPendapatanService.fetchRenewals(days: 30),
          (data) {
            renewalList = data;
          },
        ),

        // TARGET SALES
        _loadSection<List<Map<String, dynamic>>>(
          'targets',
          PelangganPendapatanService.fetchTargets,
          (data) {
            targetList = data;
          },
        ),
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
  // HELPER WIDGET
  // ==========================================

  Widget _card(Widget child) {
    return Card(
      color: Colors.white,
      elevation: 1,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),

        side: BorderSide(color: Colors.grey.shade200),
      ),

      child: child,
    );
  }

  Widget _loading() {
    return const Padding(
      padding: EdgeInsets.all(24),

      child: Center(child: CircularProgressIndicator(color: primaryColor)),
    );
  }

  Widget _empty(String message) {
    return Padding(
      padding: const EdgeInsets.all(22),

      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,

          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ),
    );
  }

  Widget _errorBox(String message) {
    return Padding(
      padding: const EdgeInsets.all(12),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            message,

            style: const TextStyle(fontSize: 12, color: Colors.red),
          ),

          TextButton(
            onPressed: isLoading ? null : loadRevenueData,

            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(String title, VoidCallback? onPressed) {
    return OutlinedButton(
      onPressed: onPressed,

      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.grey.shade800,
        visualDensity: VisualDensity.compact,

        side: BorderSide(color: Colors.grey.shade300),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),

      child: Text(title, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _primaryButton(String title, VoidCallback? onPressed) {
    return ElevatedButton(
      onPressed: onPressed,

      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),

      child: Text(title, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _badge(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

      decoration: BoxDecoration(
        color: const Color(0xFFD0F0E8),
        borderRadius: BorderRadius.circular(6),
      ),

      child: Text(
        value,

        style: const TextStyle(
          color: primaryColor,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,

      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),

      contentPadding: const EdgeInsets.all(12),
    );
  }

  Widget _detailItem(String label, dynamic value) {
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

          Text(
            _text(value),

            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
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
        if (isLoading || _saving || _preparing)
          const LinearProgressIndicator(color: primaryColor),

        Expanded(
          child: RefreshIndicator(
            color: primaryColor,
            onRefresh: loadRevenueData,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              children: [
                Text(
                  'Pendapatan berulang hanya dihitung '
                  'dari langganan aktif. Pendapatan '
                  'sekali bayar (proyek) tidak masuk '
                  'hitungan ini; kas dihitung dari '
                  'invoice yang sudah dibayar.',

                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),

                const SizedBox(height: 16),

                // ERROR STATISTIK
                if (_errors['summary'] != null) _errorBox(_errors['summary']!),

                // KARTU METRIK
                _buildMetrics(),

                const SizedBox(height: 16),

                // PERPANJANGAN 30 HARI
                _buildRenewalMetric(),

                const SizedBox(height: 16),

                // TOMBOL TAMBAH
                _buildActions(),

                const SizedBox(height: 16),

                // LANGGANAN
                _buildSection(
                  title: 'Langganan',
                  keyName: 'subscriptions',
                  items: langgananList,

                  emptyMessage:
                      'Belum ada langganan. '
                      'Deal menang dengan line item '
                      'recurring dapat membuat langganan.',

                  itemBuilder: _buildSubscriptionItem,
                ),

                const SizedBox(height: 16),

                // RENEWAL
                _buildSection(
                  title: 'Renewal 30 hari',
                  keyName: 'renewals',
                  items: renewalList,

                  emptyMessage:
                      'Tidak ada perpanjangan '
                      'dalam waktu dekat.',

                  itemBuilder: _buildRenewalItem,
                ),

                const SizedBox(height: 16),

                // TARGET SALES
                _buildSection(
                  title: 'Target sales',
                  keyName: 'targets',
                  items: targetList,

                  emptyMessage: 'Belum ada target.',

                  itemBuilder: _buildTargetItem,
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // METRIK PENDAPATAN DINAMIS
  // ==========================================

  Widget _buildMetrics() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GridView.count(
          crossAxisCount: constraints.maxWidth >= 850 ? 4 : 2,

          shrinkWrap: true,

          physics: const NeverScrollableScrollPhysics(),

          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.15,

          children: [
            // PENDAPATAN BERULANG
            Metric(
              title: 'Pendapatan berulang',

              value: _money(revenueSummary['mrr']),

              detail:
                  'setahun '
                  '${_money(revenueSummary['arr'])}',
            ),

            // BERULANG BARU
            Metric(
              title: 'Berulang baru',

              value: _money(revenueSummary['new_mrr']),

              detail:
                  '${_count(revenueSummary['active_subscriptions'])} '
                  'langganan aktif',
            ),

            // NAIK LANGGANAN
            Metric(
              title: 'Naik langganan',

              value: _money(revenueSummary['expansion_mrr']),

              detail: 'dari perpanjangan naik',
            ),

            // BERHENTI
            Metric(
              title: 'Berhenti',

              value: _money(revenueSummary['churned_mrr']),

              detail:
                  '${_count(revenueSummary['cancelled_subscriptions'])} '
                  'batal',
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // METRIK PERPANJANGAN 30 HARI
  // ==========================================

  Widget _buildRenewalMetric() {
    return _card(
      Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const Text(
              'Perpanjangan 30 hari',

              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),

            const SizedBox(height: 6),

            Text(
              _money(revenueSummary['renewal_forecast_30d']),

              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: Color(0xFF252525),
              ),
            ),

            const SizedBox(height: 4),

            Text(
              'nilai bulanan',

              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TOMBOL TAMBAH
  // ==========================================

  Widget _buildActions() {
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,

      children: [
        _actionButton('+ Target', _busy ? null : _showTambahTargetDialog),

        _primaryButton(
          '+ Langganan',

          _busy ? null : _showTambahLanggananDialog,
        ),
      ],
    );
  }

  // ==========================================
  // SECTION DAFTAR DINAMIS
  // ==========================================

  Widget _buildSection({
    required String title,
    required String keyName,
    required List<Map<String, dynamic>>? items,
    required String emptyMessage,
    required Widget Function(Map<String, dynamic>) itemBuilder,
  }) {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Padding(
            padding: const EdgeInsets.all(16),

            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,

                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),

                if (items != null) _badge(_count(items.length)),
              ],
            ),
          ),

          const Divider(height: 1),

          if (_errors[keyName] != null)
            _errorBox(_errors[keyName]!)
          else if (items == null)
            _loading()
          else if (items.isEmpty)
            _empty(emptyMessage),

          if (items != null && items.isNotEmpty)
            ...items.asMap().entries.map((entry) {
              return Column(
                children: [
                  itemBuilder(entry.value),

                  if (entry.key < items.length - 1) const Divider(height: 1),
                ],
              );
            }),
        ],
      ),
    );
  }

  // ==========================================
  // NAMA PERUSAHAAN DARI RESPONS
  // ==========================================

  String _companyName(Map<String, dynamic> data) {
    final company = data['company'];

    if (company is Map) {
      return _text(company['name']);
    }

    return _text(
      company ?? data['company_name'],

      data['company_id'] == null ? '—' : 'Perusahaan #${data['company_id']}',
    );
  }

  String _recordName(Map<String, dynamic> data, String type) {
    return _text(
      data['name'] ?? data['title'],

      data['id'] == null ? type : '$type #${data['id']}',
    );
  }

  // ==========================================
  // ITEM LANGGANAN
  // ==========================================

  Widget _buildSubscriptionItem(Map<String, dynamic> item) {
    final name = _recordName(item, 'Langganan');

    final subscriptionId = _id(item['id']);

    final isActive = item['status'] == 'active';

    return Padding(
      padding: const EdgeInsets.all(14),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Expanded(
                child: Text(
                  name,

                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              _badge(_statusLabel(item['status'])),
            ],
          ),

          const SizedBox(height: 6),

          Text(
            _companyName(item),

            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),

          const SizedBox(height: 10),

          Text(
            _money(item['amount']),

            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            'Pembayaran: '
            '${_intervalLabel(item['billing_interval'])}',

            style: const TextStyle(fontSize: 12),
          ),

          if (item['next_renewal_at'] != null)
            Text(
              'Perpanjangan: '
              '${_formatDate(item['next_renewal_at'])}',

              style: const TextStyle(fontSize: 12),
            ),

          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 6,

            children: [
              _actionButton(
                'Detail',

                () => _showDetails('Detail Langganan', item),
              ),

              if (isActive && subscriptionId != null)
                _actionButton(
                  'Perpanjang',

                  _busy ? null : () => _changeSubscription(item, cancel: false),
                ),

              if (isActive && subscriptionId != null)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _changeSubscription(item, cancel: true),

                  child: const Text(
                    'Batalkan',

                    style: TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ITEM RENEWAL
  // ==========================================

  Widget _buildRenewalItem(Map<String, dynamic> item) {
    return Padding(
      padding: const EdgeInsets.all(14),

      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  _recordName(item, 'Perpanjangan'),

                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  _companyName(item),

                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),

                const SizedBox(height: 5),

                Text(
                  _money(item['amount']),

                  style: const TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                if (item['next_renewal_at'] != null)
                  Text(
                    _formatDate(item['next_renewal_at']),

                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),

          _actionButton('Detail', () => _showDetails('Detail Renewal', item)),
        ],
      ),
    );
  }

  // ==========================================
  // ITEM TARGET SALES
  // ==========================================

  Widget _buildTargetItem(Map<String, dynamic> item) {
    return Padding(
      padding: const EdgeInsets.all(14),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            'Target penjualan',

            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          Text(
            _money(item['target_amount']),

            style: const TextStyle(
              fontSize: 20,
              color: primaryColor,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Periode: '
            '${_formatDate(item['period_start'])}'
            ' – '
            '${_formatDate(item['period_end'])}',

            style: const TextStyle(fontSize: 12),
          ),

          const SizedBox(height: 6),

          Text(
            'Target deal: '
            '${_count(item['target_deals'])}',

            style: const TextStyle(fontSize: 12),
          ),

          if (item['user_id'] != null)
            Text(
              'Pengguna: '
              '${_text(item['user_name'], 'ID ${item['user_id']}')}',

              style: const TextStyle(fontSize: 12),
            ),

          const SizedBox(height: 8),

          _actionButton(
            'Detail',

            () => _showDetails('Detail Target Sales', item),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DETAIL DATA
  // ==========================================

  Future<void> _showDetails(String title, Map<String, dynamic> data) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: Text(title),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: SelectableText(
                const JsonEncoder.withIndent('  ').convert(data),

                style: const TextStyle(fontSize: 12),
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
  // PILIH PERUSAHAAN DARI API
  // ==========================================

  Future<Map<String, dynamic>?> _pickCompany() async {
    if (!mounted) return null;

    String query = '';

    var future = PelangganPendapatanService.fetchCompanies();

    return showDialog<Map<String, dynamic>>(
      context: context,

      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            void search() {
              updateDialog(() {
                future = PelangganPendapatanService.fetchCompanies(
                  query: query,
                );
              });
            }

            return AlertDialog(
              title: const Text('Pilih Perusahaan'),

              content: SizedBox(
                width: double.maxFinite,
                height: 320,

                child: Column(
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'Cari nama perusahaan',

                        prefixIcon: const Icon(Icons.search),

                        suffixIcon: IconButton(
                          onPressed: search,

                          icon: const Icon(Icons.arrow_forward),
                        ),

                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),

                      onChanged: (value) {
                        query = value;
                      },

                      onSubmitted: (_) => search(),
                    ),

                    const SizedBox(height: 12),

                    Expanded(
                      child: FutureBuilder<List<Map<String, dynamic>>>(
                        future: future,

                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return _loading();
                          }

                          if (snapshot.hasError) {
                            return Column(
                              children: [
                                Text(_error(snapshot.error!)),

                                TextButton(
                                  onPressed: search,

                                  child: const Text('Coba lagi'),
                                ),
                              ],
                            );
                          }

                          final companies = snapshot.data ?? [];

                          if (companies.isEmpty) {
                            return _empty('Perusahaan tidak ditemukan.');
                          }

                          return ListView.separated(
                            itemCount: companies.length,

                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),

                            itemBuilder: (context, index) {
                              final company = companies[index];

                              return ListTile(
                                dense: true,

                                title: Text(
                                  _text(company['name']),

                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),

                                subtitle: Text(_text(company['city'])),

                                trailing: const Icon(
                                  Icons.chevron_right,
                                  size: 18,
                                ),

                                onTap: () {
                                  Navigator.pop(ctx, company);
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),

                  child: const Text('Batal'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================
  // PILIHAN PRODUK DINAMIS
  // ==========================================

  List<DropdownMenuItem<int>> _productOptions(
    List<Map<String, dynamic>> products,
  ) {
    return [
      const DropdownMenuItem<int>(value: 0, child: Text('Tidak dipilih')),

      ...products
          .where(
            (product) => _id(product['id']) != null && _id(product['id'])! > 0,
          )
          .map((product) {
            return DropdownMenuItem<int>(
              value: _id(product['id']),

              child: Text(
                _text(product['title']),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }),
    ];
  }

  // ==========================================
  // TAMBAH LANGGANAN
  // ==========================================

  Future<void> _showTambahLanggananDialog() async {
    if (!mounted || _busy) return;

    setState(() {
      _preparing = true;
    });

    try {
      // PILIH PERUSAHAAN
      final company = await _pickCompany();

      if (!mounted) return;

      if (company == null) return;

      final companyId = _id(company['id']);

      if (companyId == null) {
        _notify('ID perusahaan tidak tersedia.');
        return;
      }

      // AMBIL PRODUK
      final products = await PelangganPendapatanService.fetchProducts();

      if (!mounted) return;

      final formKey = GlobalKey<FormState>();

      String name = '';
      String amount = '';

      int productId = 0;
      int packageId = 0;

      final result = await showDialog<Map<String, dynamic>>(
        context: context,

        builder: (ctx) {
          return StatefulBuilder(
            builder: (dialogContext, updateDialog) {
              final selectedProduct = products.firstWhere(
                (product) => _id(product['id']) == productId,

                orElse: () => <String, dynamic>{},
              );

              final rawPackages = selectedProduct['packages'];

              final packages = rawPackages is List
                  ? rawPackages
                        .whereType<Map>()
                        .map((item) => Map<String, dynamic>.from(item))
                        .where((item) => (_id(item['id']) ?? 0) > 0)
                        .toList()
                  : <Map<String, dynamic>>[];

              return AlertDialog(
                title: const Text('Tambah Langganan'),

                content: SizedBox(
                  width: double.maxFinite,

                  child: SingleChildScrollView(
                    child: Form(
                      key: formKey,

                      child: Column(
                        mainAxisSize: MainAxisSize.min,

                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          // PERUSAHAAN
                          _detailItem('Perusahaan', company['name']),

                          // NAMA LANGGANAN
                          TextFormField(
                            decoration: _inputDecoration('Nama langganan'),

                            onChanged: (value) {
                              name = value;
                            },

                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Nama wajib diisi';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 12),

                          // PRODUK
                          DropdownButtonFormField<int>(
                            initialValue: productId,
                            isExpanded: true,

                            decoration: _inputDecoration('Produk'),

                            items: _productOptions(products),

                            onChanged: (value) {
                              updateDialog(() {
                                productId = value ?? 0;
                                packageId = 0;
                              });
                            },
                          ),

                          if (selectedProduct['is_recurring'] == false)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),

                              child: Text(
                                'Produk belum ditandai '
                                'sebagai recurring pada '
                                'katalog. Pastikan '
                                'langganan diperbolehkan.',

                                style: TextStyle(
                                  color: Colors.orange.shade800,
                                  fontSize: 11,
                                ),
                              ),
                            ),

                          const SizedBox(height: 12),

                          // PAKET
                          if (packages.isNotEmpty)
                            DropdownButtonFormField<int>(
                              key: ValueKey(productId),

                              initialValue: packageId,
                              isExpanded: true,

                              decoration: _inputDecoration('Paket'),

                              items: [
                                const DropdownMenuItem<int>(
                                  value: 0,

                                  child: Text('Tidak dipilih'),
                                ),

                                ...packages.map((package) {
                                  return DropdownMenuItem<int>(
                                    value: _id(package['id']),

                                    child: Text(
                                      _text(
                                        package['name'] ?? package['title'],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }),
                              ],

                              onChanged: (value) {
                                packageId = value ?? 0;
                              },
                            )
                          else
                            Container(
                              width: double.infinity,

                              padding: const EdgeInsets.all(12),

                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,

                                borderRadius: BorderRadius.circular(8),
                              ),

                              child: Text(
                                productId == 0
                                    ? 'Pilih produk untuk '
                                          'melihat paket.'
                                    : 'Belum ada paket '
                                          'untuk produk ini.',

                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),

                          const SizedBox(height: 12),

                          // NOMINAL
                          TextFormField(
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),

                            decoration: _inputDecoration(
                              'Nominal langganan (Rp)',
                              hint: 'Contoh: 500000',
                            ),

                            onChanged: (value) {
                              amount = value;
                            },

                            validator: (value) {
                              final number = double.tryParse(
                                value?.trim() ?? '',
                              );

                              if (number == null ||
                                  !number.isFinite ||
                                  number <= 0) {
                                return 'Masukkan nominal valid';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 12),

                          // INTERVAL
                          const TextFormFieldPlaceholder(),

                          const SizedBox(height: 10),

                          const Text(
                            'Data akan disimpan '
                            'ke server PilarCare.',

                            style: TextStyle(fontSize: 11, color: Colors.grey),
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

                    Navigator.pop(ctx, {
                      'name': name.trim(),

                      'amount': double.parse(amount.trim()),

                      'product_id': productId == 0 ? null : productId,

                      'package_id': packageId == 0 ? null : packageId,
                    });
                  }),
                ],
              );
            },
          );
        },
      );

      if (!mounted) return;

      if (result == null) return;

      await _save(() async {
        await PelangganPendapatanService.createSubscription(
          companyId: companyId,

          name: result['name'].toString(),

          amount: (result['amount'] as num).toDouble(),

          billingInterval: 'monthly',

          productId: _id(result['product_id']),

          packageId: _id(result['package_id']),
        );
      }, 'Permintaan tambah langganan berhasil diproses.');
    } catch (error) {
      _notify('Gagal menyiapkan formulir: ${_error(error)}');
    } finally {
      if (mounted) {
        setState(() {
          _preparing = false;
        });
      }
    }
  }

  // ==========================================
  // TAMBAH TARGET SALES
  // ==========================================

  Future<void> _showTambahTargetDialog() async {
    if (!mounted || _busy) return;

    setState(() {
      _preparing = true;
    });

    try {
      final options = await Future.wait<List<Map<String, dynamic>>>([
        PelangganPendapatanService.fetchProducts(),

        PelangganPendapatanService.fetchUsers(),
      ]);

      if (!mounted) return;

      final products = options[0];
      final users = options[1];

      final now = DateTime.now();

      final firstDay = DateTime(now.year, now.month, 1);

      final lastDay = DateTime(now.year, now.month + 1, 0);

      String periodStart = _dateString(firstDay);

      String periodEnd = _dateString(lastDay);

      String targetAmount = '';
      String targetDeals = '0';

      int userId = 0;
      int productId = 0;

      final formKey = GlobalKey<FormState>();

      final result = await showDialog<Map<String, dynamic>>(
        context: context,

        builder: (ctx) {
          return AlertDialog(
            title: const Text('Tambah Target Sales'),

            content: SizedBox(
              width: double.maxFinite,

              child: SingleChildScrollView(
                child: Form(
                  key: formKey,

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      // PERIODE MULAI
                      TextFormField(
                        initialValue: periodStart,

                        decoration: _inputDecoration(
                          'Periode mulai',
                          hint: 'YYYY-MM-DD',
                        ),

                        onChanged: (value) {
                          periodStart = value;
                        },

                        validator: (value) {
                          if (_validDate(value ?? '') == null) {
                            return 'Tanggal tidak valid';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      // PERIODE BERAKHIR
                      TextFormField(
                        initialValue: periodEnd,

                        decoration: _inputDecoration(
                          'Periode berakhir',
                          hint: 'YYYY-MM-DD',
                        ),

                        onChanged: (value) {
                          periodEnd = value;
                        },

                        validator: (value) {
                          final start = _validDate(periodStart);

                          final end = _validDate(value ?? '');

                          if (end == null) {
                            return 'Tanggal tidak valid';
                          }

                          if (start != null && end.isBefore(start)) {
                            return 'Tanggal akhir terlalu awal';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      // TARGET NOMINAL
                      TextFormField(
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),

                        decoration: _inputDecoration(
                          'Target penjualan (Rp)',
                          hint: 'Contoh: 10000000',
                        ),

                        onChanged: (value) {
                          targetAmount = value;
                        },

                        validator: (value) {
                          final number = double.tryParse(value?.trim() ?? '');

                          if (number == null ||
                              !number.isFinite ||
                              number < 0) {
                            return 'Nominal tidak valid';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      // TARGET JUMLAH DEAL
                      TextFormField(
                        initialValue: targetDeals,

                        keyboardType: TextInputType.number,

                        decoration: _inputDecoration('Target jumlah deal'),

                        onChanged: (value) {
                          targetDeals = value;
                        },

                        validator: (value) {
                          final number = int.tryParse(value?.trim() ?? '');

                          if (number == null || number < 0) {
                            return 'Jumlah deal tidak valid';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      // PILIH USER
                      DropdownButtonFormField<int>(
                        initialValue: userId,
                        isExpanded: true,

                        decoration: _inputDecoration('Pengguna sales'),

                        items: [
                          const DropdownMenuItem<int>(
                            value: 0,

                            child: Text('Tidak dipilih'),
                          ),

                          ...users
                              .where((user) => (_id(user['id']) ?? 0) > 0)
                              .map((user) {
                                return DropdownMenuItem<int>(
                                  value: _id(user['id']),

                                  child: Text(
                                    '${_text(user['name'])} '
                                    '(${_text(user['role'])} '
                                    '#${user['id']})',

                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }),
                        ],

                        onChanged: (value) {
                          userId = value ?? 0;
                        },
                      ),

                      const SizedBox(height: 12),

                      // PRODUK
                      DropdownButtonFormField<int>(
                        initialValue: productId,
                        isExpanded: true,

                        decoration: _inputDecoration('Produk'),

                        items: _productOptions(products),

                        onChanged: (value) {
                          productId = value ?? 0;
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

                Navigator.pop(ctx, {
                  'period_start': periodStart.trim(),

                  'period_end': periodEnd.trim(),

                  'target_amount': double.parse(targetAmount.trim()),

                  'target_deals': int.parse(targetDeals.trim()),

                  'user_id': userId == 0 ? null : userId,

                  'product_id': productId == 0 ? null : productId,
                });
              }),
            ],
          );
        },
      );

      if (!mounted) return;

      if (result == null) return;

      await _save(() async {
        await PelangganPendapatanService.createTarget(
          periodStart: result['period_start'].toString(),

          periodEnd: result['period_end'].toString(),

          targetAmount: (result['target_amount'] as num).toDouble(),

          targetDeals: result['target_deals'] as int,

          userId: _id(result['user_id']),

          productId: _id(result['product_id']),
        );
      }, 'Permintaan tambah target berhasil diproses.');
    } catch (error) {
      _notify('Gagal menyiapkan target: ${_error(error)}');
    } finally {
      if (mounted) {
        setState(() {
          _preparing = false;
        });
      }
    }
  }

  // ==========================================
  // PERPANJANG ATAU BATALKAN LANGGANAN
  // ==========================================

  Future<void> _changeSubscription(
    Map<String, dynamic> item, {
    required bool cancel,
  }) async {
    if (!mounted || _busy) return;

    final id = _id(item['id']);

    if (id == null) {
      _notify('ID langganan tidak tersedia.');
      return;
    }

    final name = _recordName(item, 'Langganan');

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: Text(cancel ? 'Batalkan Langganan' : 'Perpanjang Langganan'),

          content: Text(
            cancel
                ? 'Batalkan langganan $name?\n\n'
                      'Perubahan akan memengaruhi '
                      'data langganan pada server.'
                : 'Perpanjang langganan $name?\n\n'
                      'Perubahan akan disimpan '
                      'ke server PilarCare.',
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),

              child: const Text('Kembali'),
            ),

            _primaryButton(
              cancel ? 'Batalkan' : 'Perpanjang',

              () => Navigator.pop(ctx, true),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true || _busy) {
      return;
    }

    await _save(
      () async {
        if (cancel) {
          await PelangganPendapatanService.cancelSubscription(id);
        } else {
          await PelangganPendapatanService.renewSubscription(id);
        }
      },

      cancel
          ? 'Permintaan pembatalan berhasil diproses.'
          : 'Permintaan perpanjangan berhasil diproses.',
    );
  }

  // ==========================================
  // SIMPAN DAN REFRESH DATA
  // ==========================================

  Future<void> _save(
    Future<void> Function() operation,
    String successMessage,
  ) async {
    if (!mounted || _saving) return;

    setState(() {
      _saving = true;
    });

    try {
      await operation();

      if (!mounted) return;

      _notify(successMessage);

      await loadRevenueData();
    } catch (error) {
      if (!mounted) return;

      _notify(
        'Penyimpanan belum dapat dikonfirmasi: '
        '${_error(error)}. '
        'Periksa data sebelum mencoba kembali.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }
}

// ==========================================
// WIDGET INTERVAL PEMBAYARAN
// ==========================================

class TextFormFieldPlaceholder extends StatelessWidget {
  const TextFormFieldPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: 'Interval pembayaran',

        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),

        contentPadding: const EdgeInsets.all(12),
      ),

      child: const Text('Bulanan', style: TextStyle(fontSize: 13)),
    );
  }
}
