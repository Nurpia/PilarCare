import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../services/prospek_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

class ProspekPage extends StatefulWidget {
  const ProspekPage({super.key});

  @override
  State<ProspekPage> createState() => _ProspekPageState();
}

class _ProspekPageState extends State<ProspekPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final TextEditingController _searchController = TextEditingController();

  Timer? _refreshTimer;
  Timer? _searchDebounce;

  static const int _limit = 30;

  // ==========================================
  // STATE PERUSAHAAN
  // ==========================================

  String searchCompany = '';
  String selectedLiniProduk = 'Semua lini';

  bool isLoadingCompanies = false;
  bool _isLoadingMoreCompanies = false;
  bool _hasMoreCompanies = true;

  String? companiesErrorMessage;

  int? _companyCursor;
  int _companyRequest = 0;
  int _companyPages = 0;

  List<Map<String, dynamic>> apiCompanies = [];

  // ==========================================
  // STATE PROSPEK MASUK
  // ==========================================

  String selectedFilterStatus = 'all';

  bool isLoadingLeads = false;
  bool _isLoadingMoreLeads = false;
  bool _hasMoreLeads = true;

  String? leadsErrorMessage;

  int? _leadCursor;
  int _leadRequest = 0;
  int _leadPages = 0;

  List<Map<String, dynamic>> apiLeads = [];

  Map<String, dynamic> leadCounts = {};

  bool _saving = false;

  // ==========================================
  // FILTER
  // ==========================================

  static const Map<String, String> productLines = {
    'Semua lini': '',
    'SIM Klinik': 'simklinik',
    'SIMRS': 'simrs',
    'PilarHR': 'pilarhr',
    'PilarPOS': 'pilarpos',
  };

  static const Map<String, String> statusLabels = {
    'all': 'Semua',
    'new': 'Baru',
    'contacted': 'Sudah dihubungi',
    'won': 'Berhasil',
    'lost': 'Tidak berhasil',
  };

  // ==========================================
  // INITIAL LOAD DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 2, vsync: this);

    loadCompanies();
    loadLeads();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted ||
          _saving ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      if (_tabController.index == 0) {
        if (_companyPages <= 1 && _searchDebounce?.isActive != true) {
          loadCompanies(silent: true);
        }
      } else {
        if (_leadPages <= 1) {
          loadLeads(silent: true);
        }
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _searchDebounce?.cancel();

    _searchController.dispose();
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

  String _error(Object error) {
    return ConversationStore.describeError(error);
  }

  String _productLabel(dynamic value) {
    final line = _text(value, '').toLowerCase();

    switch (line) {
      case 'simklinik':
        return 'SIM Klinik';

      case 'simrs':
        return 'SIMRS';

      case 'pilarhr':
        return 'PilarHR';

      case 'pilarpos':
        return 'PilarPOS';

      default:
        return _text(value);
    }
  }

  String _location(Map<String, dynamic> company) {
    final values = [
      _text(company['city'], ''),
      _text(company['province'], ''),
    ].where((item) => item.isNotEmpty).toSet();

    return values.isEmpty ? '—' : values.join(', ');
  }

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

    final hour = date.hour.toString().padLeft(2, '0');

    final minute = date.minute.toString().padLeft(2, '0');

    return '${date.day} ${months[date.month - 1]},'
        '\n$hour.$minute';
  }

  String _statusLabel(dynamic value) {
    final status = _text(value, '');

    return statusLabels[status] ?? _text(value);
  }

  String _countLabel(String status) {
    if (leadCounts.isEmpty) return '—';

    if (status == 'all') {
      const keys = ['new', 'contacted', 'won', 'lost'];

      if (keys.any((key) => _id(leadCounts[key]) == null)) {
        return '—';
      }

      final total = keys.fold<int>(
        0,
        (sum, key) => sum + (_id(leadCounts[key]) ?? 0),
      );

      return total.toString();
    }

    return _id(leadCounts[status])?.toString() ?? '—';
  }

  void _notify(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  List<Map<String, dynamic>> _mergeItems(
    List<Map<String, dynamic>> oldItems,
    List<Map<String, dynamic>> newItems,
  ) {
    final result = <String, Map<String, dynamic>>{};

    for (final item in [...oldItems, ...newItems]) {
      final id = item['id'];

      if (id != null) {
        result[id.toString()] = item;
      }
    }

    return result.values.toList();
  }

  // ==========================================
  // LOAD PERUSAHAAN
  // ==========================================

  Future<void> loadCompanies({bool more = false, bool silent = false}) async {
    if (!mounted) return;

    if ((more || silent) && (isLoadingCompanies || _isLoadingMoreCompanies)) {
      return;
    }

    if (more && (!_hasMoreCompanies || _companyCursor == null)) {
      return;
    }

    final request = ++_companyRequest;
    final cursor = more ? _companyCursor : null;

    setState(() {
      companiesErrorMessage = null;

      isLoadingCompanies = !more;
      _isLoadingMoreCompanies = more;

      if (!more && !silent) {
        apiCompanies = [];
        _companyCursor = null;
        _companyPages = 0;
        _hasMoreCompanies = true;
      }
    });

    try {
      final productLine = productLines[selectedLiniProduk];

      final results = await ProspekService.fetchCompanies(
        query: searchCompany,
        productLine: productLine,
        cursor: cursor,
        limit: _limit,
      );

      if (!mounted || request != _companyRequest) {
        return;
      }

      // MENGAMBIL ID PERUSAHAAN
      final companyIds = results
          .map((company) => _id(company['id']))
          .whereType<int>()
          .toSet()
          .toList();

      // MENGAMBIL RINGKASAN CHAT
      Map<String, dynamic> chatSummary = {};
      bool chatSummaryFailed = false;

      try {
        chatSummary = await ProspekService.fetchCompanyChatSummary(companyIds);
      } catch (_) {
        chatSummaryFailed = true;
      }

      if (!mounted || request != _companyRequest) {
        return;
      }

      final supportedFormat = chatSummary.keys.every(
        (key) => int.tryParse(key) != null,
      );

      // MENGGABUNGKAN PERUSAHAAN DAN CHAT
      final enrichedResults = results.map((company) {
        final companyId = company['id'].toString();

        return <String, dynamic>{
          ...company,
          '_chat_summary': chatSummary[companyId],
          '_chat_summary_failed': chatSummaryFailed,
          '_chat_summary_supported': supportedFormat,
        };
      }).toList();

      final merged = _mergeItems(more ? apiCompanies : [], enrichedResults);

      final nextCursor = results.isNotEmpty ? _id(results.last['id']) : null;

      final hasNewItems = !more || merged.length > apiCompanies.length;

      setState(() {
        apiCompanies = merged;

        _companyCursor = nextCursor;

        _hasMoreCompanies =
            results.length >= _limit &&
            nextCursor != null &&
            nextCursor != cursor &&
            hasNewItems;

        _companyPages = more ? _companyPages + 1 : 1;
      });
    } catch (error) {
      if (mounted && request == _companyRequest) {
        setState(() {
          companiesErrorMessage = _error(error);
        });
      }
    } finally {
      if (mounted && request == _companyRequest) {
        setState(() {
          isLoadingCompanies = false;
          _isLoadingMoreCompanies = false;
        });
      }
    }
  }

  // ==========================================
  // LOAD PROSPEK MASUK
  // ==========================================

  Future<void> loadLeads({bool more = false, bool silent = false}) async {
    if (!mounted) return;

    if ((more || silent) && (isLoadingLeads || _isLoadingMoreLeads)) {
      return;
    }

    if (more && (!_hasMoreLeads || _leadCursor == null)) {
      return;
    }

    final request = ++_leadRequest;
    final cursor = more ? _leadCursor : null;

    setState(() {
      leadsErrorMessage = null;

      isLoadingLeads = !more;
      _isLoadingMoreLeads = more;

      if (!more && !silent) {
        apiLeads = [];
        _leadCursor = null;
        _leadPages = 0;
        _hasMoreLeads = true;
      }
    });

    try {
      final response = await ProspekService.fetchLeads(
        status: selectedFilterStatus == 'all' ? null : selectedFilterStatus,
        cursor: cursor,
        limit: _limit,
      );

      final results = ProspekService.asList(response['items']);

      final counts = ProspekService.asMap(response['counts']);

      final nextCursor = _id(response['next_cursor']);

      if (!mounted || request != _leadRequest) {
        return;
      }

      final merged = _mergeItems(more ? apiLeads : [], results);

      final hasNewItems = !more || merged.length > apiLeads.length;

      setState(() {
        apiLeads = merged;
        leadCounts = counts;

        _leadCursor = nextCursor;

        _hasMoreLeads =
            nextCursor != null &&
            nextCursor != cursor &&
            results.isNotEmpty &&
            hasNewItems;

        _leadPages = more ? _leadPages + 1 : 1;
      });
    } catch (error) {
      if (mounted && request == _leadRequest) {
        setState(() {
          leadsErrorMessage = _error(error);
        });
      }
    } finally {
      if (mounted && request == _leadRequest) {
        setState(() {
          isLoadingLeads = false;
          _isLoadingMoreLeads = false;
        });
      }
    }
  }

  // ==========================================
  // PENCARIAN PERUSAHAAN
  // ==========================================

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();

    _companyRequest++;

    setState(() {
      searchCompany = value.trim();

      apiCompanies = [];

      _companyCursor = null;
      _companyPages = 0;
      _hasMoreCompanies = true;

      isLoadingCompanies = true;
      _isLoadingMoreCompanies = false;

      companiesErrorMessage = null;
    });

    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) loadCompanies();
    });
  }

  void _searchNow() {
    _searchDebounce?.cancel();

    setState(() {
      searchCompany = _searchController.text.trim();
    });

    FocusScope.of(context).unfocus();

    loadCompanies();
  }

  Future<void> _refreshCompanies() async {
    _searchDebounce?.cancel();

    await loadCompanies();
  }

  // ==========================================
  // CHAT TERAKHIR PERUSAHAAN
  // ==========================================

  String _lastCompanyActivity(Map<String, dynamic> company) {
    if (company['_chat_summary_failed'] == true) {
      return 'Gagal memuat';
    }

    if (company['_chat_summary_supported'] == false) {
      return 'Format belum dikenali';
    }

    final summary = company['_chat_summary'];

    if (summary == null) {
      return '—';
    }

    if (summary is String) {
      return _text(summary);
    }

    if (summary is Map) {
      if (summary.isEmpty) return '—';

      final message = _text(
        summary['last_message'] ?? summary['snippet'] ?? summary['last_text'],
        '',
      );

      final date = summary['last_message_at'] ?? summary['last_at'];

      final formattedDate = date != null ? _formatDate(date) : '';

      final parts = [
        message,
        formattedDate,
      ].where((value) => value.isNotEmpty).toList();

      return parts.isEmpty ? 'Format belum dikenali' : parts.join('\n');
    }

    return 'Format belum dikenali';
  }

  // ==========================================
  // HELPER WIDGET
  // ==========================================

  Widget _loading() {
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Center(child: CircularProgressIndicator(color: primaryColor)),
    );
  }

  Widget _empty(String message) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ),
    );
  }

  Widget _errorBox(String message, VoidCallback retry) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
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

          TextButton(onPressed: retry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }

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

  Widget _actionButton(String title, VoidCallback? onPressed) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        foregroundColor: Colors.grey.shade800,
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Text(title, style: const TextStyle(fontSize: 11)),
    );
  }

  Widget _primaryButton(String title, VoidCallback onPressed) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
      onPressed: onPressed,
      child: Text(title),
    );
  }

  Widget _chip({
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(
          title,
          style: TextStyle(
            fontSize: 11,
            color: Colors.black87,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        selected: selected,
        selectedColor: const Color(0xFFD0F0E8),
        backgroundColor: Colors.white,
        onSelected: (_) => onTap(),
      ),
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
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  DataColumn _column(String title) {
    return DataColumn(
      label: Text(
        title,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _loadMore({required bool loading, required VoidCallback? onPressed}) {
    return OutlinedButton(
      onPressed: loading ? null : onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(40),
        foregroundColor: Colors.grey.shade700,
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: primaryColor,
              ),
            )
          : const Text('Muat lebih banyak', style: TextStyle(fontSize: 12)),
    );
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
            tabs: const [
              Tab(text: 'Perusahaan'),
              Tab(text: 'Prospek masuk'),
            ],
          ),
        ),

        if (_saving) const LinearProgressIndicator(color: primaryColor),

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [_buildPerusahaanTab(), _buildProspekMasukTab()],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB PERUSAHAAN
  // ==========================================

  Widget _buildPerusahaanTab() {
    return RefreshIndicator(
      color: primaryColor,
      onRefresh: _refreshCompanies,
      child: ListView(
        key: const PageStorageKey('companies'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Prospek perusahaan hasil riset. '
            'Buka detail untuk melihat informasi '
            'perusahaan.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),

          const SizedBox(height: 12),

          // SEARCH BAR
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            onSubmitted: (_) => _searchNow(),
            textInputAction: TextInputAction.search,

            decoration: InputDecoration(
              hintText: 'Cari nama perusahaan',

              prefixIcon: const Icon(
                Icons.search,
                color: Colors.grey,
                size: 18,
              ),

              suffixIcon: IconButton(
                tooltip: 'Cari perusahaan',
                onPressed: _searchNow,
                icon: const Icon(Icons.arrow_forward),
              ),

              filled: true,
              fillColor: Colors.white,

              contentPadding: const EdgeInsets.symmetric(horizontal: 12),

              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),

              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),

                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ==================================
          // TOMBOL AKSI PERUSAHAAN
          // ==================================
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _actionButton('Impor csv', _saving ? null : _importCsv),

                const SizedBox(width: 6),

                _actionButton(
                  'Cari prospek baru',
                  _saving ? null : _showCariProspekDialog,
                ),

                const SizedBox(width: 6),

                _actionButton(
                  '+ Perusahaan',
                  _saving ? null : _showTambahPerusahaanDialog,
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // FILTER LINI PRODUK
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: productLines.keys.map((line) {
                return _chip(
                  title: line,

                  selected: selectedLiniProduk == line,

                  onTap: () {
                    if (selectedLiniProduk == line) {
                      return;
                    }

                    _searchDebounce?.cancel();

                    setState(() {
                      selectedLiniProduk = line;
                    });

                    loadCompanies();
                  },
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 16),

          // ERROR
          if (companiesErrorMessage != null)
            _errorBox(companiesErrorMessage!, () => loadCompanies()),

          // LOADING
          if (isLoadingCompanies && apiCompanies.isEmpty)
            _loading()
          else if (apiCompanies.isEmpty && companiesErrorMessage == null)
            _card(_empty('Tidak ada perusahaan ditemukan.')),

          // TABEL
          if (apiCompanies.isNotEmpty) _buildCompanyTable(),

          const SizedBox(height: 16),

          // PAGINATION
          if (_hasMoreCompanies && apiCompanies.isNotEmpty)
            _loadMore(
              loading: _isLoadingMoreCompanies,
              onPressed: isLoadingCompanies
                  ? null
                  : () => loadCompanies(more: true),
            ),

          if (!_hasMoreCompanies && apiCompanies.isNotEmpty)
            _empty('Semua hasil perusahaan telah dimuat.'),
        ],
      ),
    );
  }

  // ==========================================
  // TABEL PERUSAHAAN
  // ==========================================

  Widget _buildCompanyTable() {
    return _card(
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 20,
          dataRowMinHeight: 54,
          dataRowMaxHeight: 110,

          columns: [
            _column('Perusahaan'),
            _column('Lini'),
            _column('Industri'),
            _column('Lokasi'),
            _column('Situs'),
            _column('Terakhir'),
            _column('Aksi'),
          ],

          rows: apiCompanies.map((company) {
            return DataRow(
              cells: [
                // NAMA PERUSAHAAN
                DataCell(
                  Text(
                    _text(company['name']),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: primaryColor,
                    ),
                  ),

                  onTap: () => _showCompanyDetail(company),
                ),

                // LINI
                DataCell(_badge(_productLabel(company['product_line']))),

                // INDUSTRI
                DataCell(
                  Text(
                    _text(company['industry']),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),

                // LOKASI
                DataCell(
                  SizedBox(
                    width: 170,
                    child: Text(
                      _location(company),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),

                // SITUS
                DataCell(
                  SizedBox(
                    width: 180,
                    child: Text(
                      _text(company['website']),
                      style: const TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),

                // CHAT TERAKHIR
                DataCell(
                  SizedBox(
                    width: 180,
                    child: Text(
                      _lastCompanyActivity(company),

                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                      ),

                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),

                // AKSI
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // TOMBOL BUKA
                      OutlinedButton(
                        onPressed: () => _showCompanyDetail(company),

                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryColor,

                          visualDensity: VisualDensity.compact,

                          side: BorderSide(color: Colors.grey.shade300),
                        ),

                        child: const Text(
                          'Buka',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),

                      const SizedBox(width: 6),

                      // TOMBOL HAPUS
                      // Endpoint masih belum
                      // terverifikasi.
                      Tooltip(
                        message:
                            'API hapus belum tersedia '
                            'atau belum terverifikasi.',

                        child: OutlinedButton(
                          onPressed: null,

                          style: OutlinedButton.styleFrom(
                            disabledForegroundColor: Colors.red.shade300,

                            visualDensity: VisualDensity.compact,

                            side: BorderSide(color: Colors.red.shade200),
                          ),

                          child: const Text(
                            'Hapus',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // TAB PROSPEK MASUK
  // ==========================================

  Widget _buildProspekMasukTab() {
    return RefreshIndicator(
      color: primaryColor,
      onRefresh: () => loadLeads(),
      child: ListView(
        key: const PageStorageKey('leads'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Prospek yang masuk dari asisten AI '
            'dan riset. Verifikasi nomor sebelum '
            'dihubungi, lalu perbarui status '
            'setelah ditindaklanjuti.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),

          const SizedBox(height: 12),

          // FILTER STATUS DINAMIS
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['all', 'new', 'contacted', 'won', 'lost'].map((
                status,
              ) {
                return _chip(
                  title:
                      '${statusLabels[status]} '
                      '${_countLabel(status)}',

                  selected: selectedFilterStatus == status,

                  onTap: () {
                    if (selectedFilterStatus == status) {
                      return;
                    }

                    setState(() {
                      selectedFilterStatus = status;
                    });

                    loadLeads();
                  },
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 16),

          if (leadsErrorMessage != null)
            _errorBox(leadsErrorMessage!, () => loadLeads()),

          if (isLoadingLeads && apiLeads.isEmpty)
            _loading()
          else if (apiLeads.isEmpty && leadsErrorMessage == null)
            _card(_empty('Tidak ada prospek ditemukan.')),

          if (apiLeads.isNotEmpty) _buildLeadTable(),

          const SizedBox(height: 16),

          if (_hasMoreLeads && apiLeads.isNotEmpty)
            _loadMore(
              loading: _isLoadingMoreLeads,
              onPressed: isLoadingLeads ? null : () => loadLeads(more: true),
            ),

          if (!_hasMoreLeads && apiLeads.isNotEmpty)
            _empty('Semua hasil prospek telah dimuat.'),
        ],
      ),
    );
  }

  // ==========================================
  // TABEL PROSPEK MASUK
  // ==========================================

  Widget _buildLeadTable() {
    return _card(
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 16,
          dataRowMinHeight: 76,
          dataRowMaxHeight: 130,

          columns: [
            _column('Tanggal masuk'),
            _column('Prospek'),
            _column('Kontak'),
            _column('Kebutuhan'),
            _column('Produk'),
            _column('Status'),
            _column('Aksi'),
          ],

          rows: apiLeads.map((lead) {
            return DataRow(
              cells: [
                // TANGGAL MASUK
                DataCell(
                  Text(
                    _formatDate(lead['created_at']),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),

                // PROSPEK
                DataCell(
                  SizedBox(
                    width: 200,

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      mainAxisAlignment: MainAxisAlignment.center,

                      children: [
                        Text(
                          _text(lead['name']),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,

                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),

                        Text(
                          _text(lead['organization']),

                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,

                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  onTap: () => _showLeadDetail(lead),
                ),

                // KONTAK
                DataCell(
                  SizedBox(
                    width: 210,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      mainAxisAlignment: MainAxisAlignment.center,

                      children: [
                        Text(
                          _text(lead['contact_phone']),

                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        Text(
                          _text(lead['contact_email']),

                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,

                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // KEBUTUHAN
                DataCell(
                  SizedBox(
                    width: 200,
                    child: Text(
                      _text(lead['need']),
                      style: const TextStyle(fontSize: 11),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  onTap: () => _showLeadDetail(lead),
                ),

                // PRODUK
                DataCell(
                  SizedBox(
                    width: 160,
                    child: Text(
                      _text(lead['product']),
                      style: const TextStyle(fontSize: 11),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),

                // STATUS
                DataCell(_badge(_statusLabel(lead['status']))),

                // AKSI
                DataCell(
                  _actionButton(
                    'Ubah status',
                    _saving ? null : () => _showUpdateStatus(lead),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // HELPER DETAIL
  // ==========================================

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

          SelectableText(_text(value), style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }

  // ==========================================
  // DETAIL PERUSAHAAN
  // ==========================================

  Future<void> _showCompanyDetail(Map<String, dynamic> company) async {
    final companyId = _id(company['id']);

    if (companyId == null) {
      _notify('ID perusahaan tidak tersedia.');
      return;
    }

    final future = ProspekService.fetchCompanyDetail(companyId);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'Detail Perusahaan',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),

          content: SizedBox(
            width: double.maxFinite,
            child: FutureBuilder<Map<String, dynamic>>(
              future: future,

              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return _loading();
                }

                if (snapshot.hasError) {
                  return Text(
                    _error(snapshot.error!),
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  );
                }

                final response = snapshot.data ?? {};

                final detail = response['company'] is Map
                    ? ProspekService.asMap(response['company'])
                    : response;

                final data = {...company, ...detail};

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      _detailItem('Nama perusahaan', data['name']),

                      _detailItem(
                        'Lini produk',
                        _productLabel(data['product_line']),
                      ),

                      _detailItem('Industri', data['industry']),

                      _detailItem('Lokasi', _location(data)),

                      _detailItem('Negara', data['country']),

                      _detailItem('Website', data['website']),

                      _detailItem('Domain', data['domain']),

                      _detailItem(
                        'Chat terakhir',
                        _lastCompanyActivity(company),
                      ),

                      _detailItem('Catatan', data['notes']),
                    ],
                  ),
                );
              },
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
  // DETAIL PROSPEK MASUK
  // ==========================================

  Future<void> _showLeadDetail(Map<String, dynamic> lead) async {
    await showDialog<void>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: const Text('Detail Prospek'),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  _detailItem('Nama', lead['name']),

                  _detailItem('Organisasi', lead['organization']),

                  _detailItem('Nomor telepon', lead['contact_phone']),

                  _detailItem('Email', lead['contact_email']),

                  _detailItem('Produk', lead['product']),

                  _detailItem('Kebutuhan', lead['need']),

                  _detailItem('Status', _statusLabel(lead['status'])),

                  _detailItem('Tanggal masuk', _formatDate(lead['created_at'])),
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
  // UPDATE STATUS PROSPEK
  // ==========================================

  Future<void> _showUpdateStatus(Map<String, dynamic> lead) async {
    if (_saving) return;

    final leadId = _id(lead['id']);

    if (leadId == null) {
      _notify('ID prospek tidak tersedia.');
      return;
    }

    const availableStatuses = ['new', 'contacted', 'won', 'lost'];

    String selected = _text(lead['status'], 'new');

    if (!availableStatuses.contains(selected)) {
      selected = 'new';
    }

    final result = await showDialog<String>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: const Text('Ubah Status Prospek'),

          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(_text(lead['name'])),

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: selected,
                isExpanded: true,
                decoration: _inputDecoration('Status'),

                items: availableStatuses.map((status) {
                  return DropdownMenuItem(
                    value: status,
                    child: Text(statusLabels[status] ?? status),
                  );
                }).toList(),

                onChanged: (value) {
                  if (value != null) {
                    selected = value;
                  }
                },
              ),
            ],
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),

            _primaryButton('Simpan', () => Navigator.pop(ctx, selected)),
          ],
        );
      },
    );

    if (!mounted || result == null || result == lead['status'] || _saving) {
      return;
    }

    setState(() => _saving = true);

    try {
      await ProspekService.updateLead(leadId: leadId, data: {'status': result});

      if (!mounted) return;

      _notify('Status prospek berhasil diperbarui.');

      await loadLeads();
    } catch (error) {
      _notify('Gagal memperbarui status: ${_error(error)}');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ==========================================
  // TAMBAH PERUSAHAAN
  // ==========================================

  Future<void> _showTambahPerusahaanDialog() async {
    if (_saving) return;

    final formKey = GlobalKey<FormState>();

    String name = '';
    String city = '';
    String industry = '';
    String website = '';
    String domain = '';
    String? productLine;

    final result = await showDialog<Map<String, String>>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: const Text('Tambah Perusahaan'),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: Form(
                key: formKey,

                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // NAMA
                    TextFormField(
                      decoration: _inputDecoration('Nama perusahaan'),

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

                    // LINI PRODUK
                    DropdownButtonFormField<String>(
                      initialValue: productLine,
                      isExpanded: true,

                      decoration: _inputDecoration('Lini produk'),

                      items: productLines.entries
                          .where((entry) => entry.value.isNotEmpty)
                          .map((entry) {
                            return DropdownMenuItem(
                              value: entry.value,
                              child: Text(entry.key),
                            );
                          })
                          .toList(),

                      onChanged: (value) {
                        productLine = value;
                      },

                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Pilih lini produk';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 12),

                    // INDUSTRI
                    TextFormField(
                      decoration: _inputDecoration('Industri'),

                      onChanged: (value) {
                        industry = value;
                      },
                    ),

                    const SizedBox(height: 12),

                    // KOTA
                    TextFormField(
                      decoration: _inputDecoration('Kota / Lokasi'),

                      onChanged: (value) {
                        city = value;
                      },
                    ),

                    const SizedBox(height: 12),

                    // WEBSITE
                    TextFormField(
                      keyboardType: TextInputType.url,

                      decoration: _inputDecoration('Website (opsional)'),

                      onChanged: (value) {
                        website = value;
                      },
                    ),

                    const SizedBox(height: 12),

                    // DOMAIN
                    TextFormField(
                      decoration: _inputDecoration('Domain (opsional)'),

                      onChanged: (value) {
                        domain = value;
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
                'name': name,
                'city': city,
                'industry': industry,
                'product_line': productLine!,
                'website': website,
                'domain': domain,
              });
            }),
          ],
        );
      },
    );

    if (result == null || !mounted || _saving) {
      return;
    }

    setState(() => _saving = true);

    try {
      await ProspekService.createCompany(
        name: result['name'] ?? '',
        city: result['city'] ?? '',
        industry: result['industry'] ?? '',
        productLine: result['product_line']!,
        website: result['website'],
        domain: result['domain'],
      );

      if (!mounted) return;

      _notify('Perusahaan berhasil ditambahkan.');

      _searchDebounce?.cancel();
      _searchController.clear();

      setState(() {
        searchCompany = '';
        selectedLiniProduk = 'Semua lini';
      });

      await loadCompanies();
    } catch (error) {
      _notify(
        'Gagal menambahkan perusahaan: '
        '${_error(error)}',
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ==========================================
  // IMPOR CSV
  // ==========================================

  Future<void> _importCsv() async {
    if (_saving) return;

    setState(() => _saving = true);

    bool requestStarted = false;

    try {
      // MEMILIH FILE CSV DARI HP
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (file == null || !mounted) return;

      // MEMBACA FILE
      final bytes = await file.readAsBytes();

      // BATAS UKURAN LOKAL 5 MB
      if (bytes.length > 5 * 1024 * 1024) {
        _notify('Ukuran file melebihi batas 5 MB.');
        return;
      }

      final decoded = utf8.decode(bytes);

      final csv = decoded.startsWith('\uFEFF') ? decoded.substring(1) : decoded;

      if (csv.trim().isEmpty) {
        _notify('File CSV kosong.');
        return;
      }

      if (!mounted) return;

      // KONFIRMASI IMPOR
      final confirmed = await showDialog<bool>(
        context: context,

        builder: (ctx) {
          return AlertDialog(
            title: const Text('Impor CSV'),

            content: Column(
              mainAxisSize: MainAxisSize.min,

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),

                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAF9),
                    borderRadius: BorderRadius.circular(8),

                    border: Border.all(color: Colors.grey.shade300),
                  ),

                  child: Column(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        color: primaryColor,
                        size: 40,
                      ),

                      const SizedBox(height: 10),

                      Text(
                        file.name,
                        textAlign: TextAlign.center,

                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        '${(bytes.length / 1024).toStringAsFixed(1)} KB',

                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                const Text(
                  'Pastikan format CSV sesuai dengan '
                  'template perusahaan. Data akan '
                  'dikirim ke server PilarCare.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),

            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),

                child: const Text('Batal'),
              ),

              _primaryButton('Impor', () => Navigator.pop(ctx, true)),
            ],
          );
        },
      );

      if (confirmed != true || !mounted) return;

      // KIRIM CSV KE BACKEND
      requestStarted = true;

      final response = await ProspekService.importCsv(csv);

      if (!mounted) return;

      // TAMPILKAN HASIL SERVER
      await _showProspekResponse('Hasil Impor CSV', response);

      if (!mounted) return;

      // REFRESH DATA
      await Future.wait<void>([loadCompanies(), loadLeads()]);
    } on FormatException {
      _notify(
        'Format CSV atau respons server tidak valid. '
        'Pastikan file menggunakan UTF-8.',
      );
    } catch (error) {
      _notify(
        requestStarted
            ? 'Impor belum dapat dikonfirmasi: '
                  '${_error(error)}. '
                  'Periksa data sebelum mengulang impor.'
            : 'Gagal membaca CSV: ${_error(error)}',
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ==========================================
  // CARI PROSPEK BARU
  // ==========================================

  Future<void> _showCariProspekDialog() async {
    if (_saving) return;

    String query = '';

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<String>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'Cari Prospek Baru',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: Form(
                key: formKey,

                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Masukkan kriteria perusahaan '
                      'yang ingin dicari.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      autofocus: true,
                      maxLines: 4,

                      decoration: _inputDecoration(
                        'Kriteria pencarian',
                        hint:
                            'Contoh: Cari klinik gigi '
                            'di Yogyakarta',
                      ),

                      onChanged: (value) {
                        query = value;
                      },

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Kriteria wajib diisi';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 12),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),

                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAF9),
                        borderRadius: BorderRadius.circular(8),
                      ),

                      child: const Text(
                        'Proses riset akan dijalankan '
                        'melalui backend PilarCare.',
                        style: TextStyle(fontSize: 11),
                      ),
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

            _primaryButton('Mulai Riset', () {
              if (!formKey.currentState!.validate()) {
                return;
              }

              Navigator.pop(ctx, query.trim());
            }),
          ],
        );
      },
    );

    if (result == null || !mounted || _saving) {
      return;
    }

    setState(() => _saving = true);

    try {
      // KIRIM PERMINTAAN RISET
      final response = await ProspekService.createSearchRun(
        query: result,
        params: const {},
      );

      if (!mounted) return;

      // TAMPILKAN STATUS RISET
      await _showSearchRunResult(response);

      if (!mounted) return;

      // REFRESH DAFTAR
      await Future.wait<void>([loadCompanies(), loadLeads()]);
    } catch (error) {
      _notify(
        'Riset belum dapat dikonfirmasi: '
        '${_error(error)}. '
        'Periksa hasil sebelum membuat riset baru.',
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ==========================================
  // HELPER RESPONS JSON
  // ==========================================

  String _formatResponse(dynamic response) {
    if (response == null) {
      return 'Server tidak memberikan '
          'detail respons.';
    }

    return const JsonEncoder.withIndent('  ').convert(response);
  }

  // ==========================================
  // HASIL IMPOR CSV
  // ==========================================

  Future<void> _showProspekResponse(String title, dynamic response) async {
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
                _formatResponse(response),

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
  // STATUS DAN HASIL RISET
  // ==========================================

  Future<void> _showSearchRunResult(
    Map<String, dynamic> initialResponse,
  ) async {
    var response = initialResponse;

    final runId = _id(response['id'] ?? response['run_id']);

    while (true) {
      if (!mounted) return;

      final status = _text(response['status'], 'Belum tersedia');

      final checkStatus = await showDialog<bool>(
        context: context,

        builder: (ctx) {
          return AlertDialog(
            title: const Text('Status Riset'),

            content: SizedBox(
              width: double.maxFinite,

              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    if (runId != null) _detailItem('ID riset', runId),

                    _detailItem('Status', status),

                    const Divider(),

                    const Text(
                      'Respons server',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    SelectableText(
                      _formatResponse(response),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),

            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),

                child: const Text('Tutup'),
              ),

              if (runId != null)
                _primaryButton(
                  'Periksa status',
                  () => Navigator.pop(ctx, true),
                ),
            ],
          );
        },
      );

      if (!mounted) return;

      if (checkStatus != true || runId == null) {
        return;
      }

      try {
        response = await ProspekService.fetchSearchRun(runId);

        if (!mounted) return;
      } catch (error) {
        if (!mounted) return;

        _notify('Gagal memuat status: ${_error(error)}');
        return;
      }
    }
  }
}
