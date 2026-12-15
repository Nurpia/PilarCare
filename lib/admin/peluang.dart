import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/peluang_service.dart';
import '../pages/conversation_store.dart';
import 'prospek_perusahaan.dart';
import 'widgets.dart';

// ==========================================
// STATE PAGINATION
// ==========================================

class _PagedData {
  List<Map<String, dynamic>> items = [];

  int? cursor;
  int request = 0;
  int pages = 0;

  bool loading = false;
  bool loadingMore = false;
  bool failedMore = false;

  String? error;
}

// ==========================================
// HALAMAN PELUANG
// ==========================================

class PeluangPage extends StatefulWidget {
  final VoidCallback? onOpenProspek;

  const PeluangPage({super.key, this.onOpenProspek});

  @override
  State<PeluangPage> createState() => _PeluangPageState();
}

class _PeluangPageState extends State<PeluangPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  Timer? _refreshTimer;

  static const int _limit = 30;

  // ==========================================
  // STATE DAFTAR PELUANG
  // ==========================================

  final _PagedData _deals = _PagedData();

  String viewMode = 'Tabel';

  int? selectedPipelineId;
  int? selectedStageId;

  List<Map<String, dynamic>> pipelines = [];

  Map<String, dynamic> dealReport = {};

  String? dealReportError;
  String? pipelineError;

  bool _refreshingDeals = false;

  // ==========================================
  // STATE ALUR PER TAHAP
  // ==========================================

  final _PagedData _leads = _PagedData();

  Map<String, dynamic> leadReport = {};
  Map<String, dynamic> leadCounts = {};

  String selectedProductLine = 'all';
  String selectedLeadStage = 'all';

  String? leadReportError;

  bool _refreshingLeads = false;
  bool _saving = false;

  // ==========================================
  // LABEL
  // ==========================================

  static const Map<String, String> productLabels = {
    'simklinik': 'SIM Klinik',
    'simrs': 'SIMRS',
    'pilarhr': 'PilarHR',
    'pilarpos': 'PilarPOS',
    'lainnya': 'Lainnya',
  };

  static const Map<String, String> leadStageLabels = {
    'new': 'Baru',
    'qualified': 'Terkualifikasi',
    'contacted': 'Dihubungi',
    'proposal': 'Proposal',
    'negotiation': 'Negosiasi',
    'won': 'Menang',
    'lost': 'Batal',
  };

  static const Map<String, String> priorityLabels = {
    'perlu_kaji': 'Perlu kaji',
    'prioritas': 'Prioritas',
    'menjanjikan': 'Menjanjikan',
    'rendah': 'Rendah',
  };

  // ==========================================
  // INITIAL LOAD DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 2, vsync: this);

    _refreshDeals();
    _refreshLeads();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted ||
          _saving ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      if (_tabController.index == 0) {
        if (_deals.pages <= 1 && !_deals.loading && !_deals.loadingMore) {
          _refreshDeals(silent: true);
        }
      } else {
        if (_leads.pages <= 1 && !_leads.loading && !_leads.loadingMore) {
          _refreshLeads(silent: true);
        }
      }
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

  num? _number(dynamic value) {
    if (value is num) return value;

    return num.tryParse(value?.toString() ?? '');
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return {};
  }

  List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _error(Object error) {
    return ConversationStore.describeError(error);
  }

  String _count(dynamic value) {
    final number = _number(value);

    if (number == null) return '—';

    return number
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  }

  String _money(dynamic value, {String currency = 'IDR'}) {
    if (_number(value) == null) return '—';

    final symbol = currency == 'IDR' ? 'Rp' : currency;

    return '$symbol ${_count(value)}';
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

    return '${date.day} ${months[date.month - 1]} '
        '${date.year}, $hour.$minute';
  }

  String _productLabel(dynamic value) {
    final key = _text(value, '').toLowerCase();

    return productLabels[key] ?? _text(value);
  }

  String _leadStageLabel(dynamic value) {
    return leadStageLabels[_text(value, '')] ?? _text(value);
  }

  String _priorityLabel(dynamic value) {
    return priorityLabels[_text(value, '')] ?? _text(value);
  }

  String _dealStatus(dynamic value) {
    switch (_text(value, '').toLowerCase()) {
      case 'open':
        return 'Terbuka';

      case 'won':
        return 'Menang';

      case 'lost':
        return 'Batal';

      default:
        return _text(value);
    }
  }

  Color _priorityColor(dynamic value) {
    switch (_text(value, '')) {
      case 'prioritas':
        return primaryColor;

      case 'menjanjikan':
        return Colors.orange.shade800;

      case 'perlu_kaji':
        return Colors.amber.shade900;

      default:
        return Colors.grey.shade600;
    }
  }

  void _notify(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _json(dynamic value) {
    if (value == null) return '—';

    return const JsonEncoder.withIndent('  ').convert(value);
  }

  bool get _isBoardMode {
    return viewMode == 'Papan' || viewMode == 'Peluang saya';
  }

  // ==========================================
  // NAVIGASI KE PROSPEK PERUSAHAAN
  // ==========================================

  void _openProspekPerusahaan() {
    if (!mounted) return;

    final callback = widget.onOpenProspek;

    if (callback != null) {
      callback();
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: const Color(0xFFF8FAF9),

          appBar: AppBar(
            title: const Text(
              'Prospek',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            backgroundColor: Colors.white,
            foregroundColor: primaryColor,
            elevation: 0,
          ),

          body: const SafeArea(child: ProspekPage()),
        ),
      ),
    );
  }

  // ==========================================
  // PIPELINE DAN TAHAPAN
  // ==========================================

  List<Map<String, dynamic>> _stagesFor(int? pipelineId) {
    if (pipelineId == null) return [];

    for (final pipeline in pipelines) {
      if (_id(pipeline['id']) == pipelineId) {
        final stages = _list(pipeline['stages'])
            .where((stage) => _id(stage['id']) != null)
            .toList();

        stages.sort(
          (a, b) => (_id(a['sort']) ?? 0).compareTo(_id(b['sort']) ?? 0),
        );

        return stages;
      }
    }

    return [];
  }

  List<Map<String, dynamic>> get selectedStages {
    return _stagesFor(selectedPipelineId);
  }

  String _pipelineName(int? pipelineId) {
    for (final pipeline in pipelines) {
      if (_id(pipeline['id']) == pipelineId) {
        return _text(pipeline['name']);
      }
    }

    return '—';
  }

  Future<void> _loadPipelines() async {
    try {
      final results = await PeluangService.fetchPipelines();

      if (!mounted) return;

      final active = results
          .where(
            (item) => item['is_active'] != false && _id(item['id']) != null,
          )
          .toList();

      int? nextPipeline = selectedPipelineId;

      if (!active.any((item) => _id(item['id']) == nextPipeline)) {
        nextPipeline = null;

        for (final item in active) {
          if (item['is_default'] == true) {
            nextPipeline = _id(item['id']);
            break;
          }
        }

        if (nextPipeline == null && active.isNotEmpty) {
          nextPipeline = _id(active.first['id']);
        }
      }

      setState(() {
        pipelines = active;
        selectedPipelineId = nextPipeline;
        pipelineError = null;

        if (!selectedStages.any((item) => _id(item['id']) == selectedStageId)) {
          selectedStageId = null;
        }
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        pipelineError = _error(error);
      });
    }
  }

  // ==========================================
  // LAPORAN PELUANG
  // ==========================================

  Future<void> _loadDealReport() async {
    try {
      final result = await PeluangService.fetchDealReport();

      if (!mounted) return;

      setState(() {
        dealReport = result;
        dealReportError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        dealReportError = _error(error);
      });
    }
  }

  // ==========================================
  // LAPORAN ALUR PER TAHAP
  // ==========================================

  Future<void> _loadLeadReport() async {
    try {
      final result = await PeluangService.fetchPipelineReport();

      if (!mounted) return;

      setState(() {
        leadReport = result;
        leadReportError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        leadReportError = _error(error);
      });
    }
  }

  // ==========================================
  // REFRESH DAFTAR PELUANG
  // ==========================================

  Future<void> _refreshDeals({bool silent = false}) async {
    if (!mounted || _refreshingDeals) return;

    setState(() => _refreshingDeals = true);

    try {
      await Future.wait<void>([_loadPipelines(), _loadDealReport()]);

      if (!mounted) return;

      await _loadPage(false, silent: silent);
    } finally {
      if (mounted) {
        setState(() {
          _refreshingDeals = false;
        });
      }
    }
  }

  // ==========================================
  // REFRESH ALUR PER TAHAP
  // ==========================================

  Future<void> _refreshLeads({bool silent = false}) async {
    if (!mounted || _refreshingLeads) return;

    setState(() => _refreshingLeads = true);

    try {
      await Future.wait<void>([
        _loadLeadReport(),
        _loadPage(true, silent: silent),
      ]);
    } finally {
      if (mounted) {
        setState(() {
          _refreshingLeads = false;
        });
      }
    }
  }

  // ==========================================
  // RINGKASAN CHAT PERUSAHAAN
  // ==========================================

  Future<List<Map<String, dynamic>>> _attachChatSummary(
    List<Map<String, dynamic>> items,
  ) async {
    final companyIds = items
        .map((item) => _id(item['company_id']))
        .whereType<int>()
        .toSet()
        .toList();

    if (companyIds.isEmpty) return items;

    try {
      final summary = await PeluangService.fetchCompanyChatSummary(companyIds);

      final supported = summary.keys.every((key) => int.tryParse(key) != null);

      return items.map((item) {
        final companyId = _id(item['company_id']);

        return <String, dynamic>{
          ...item,
          '_chat_summary': summary[companyId.toString()],
          '_chat_summary_supported': supported,
          '_chat_summary_failed': false,
        };
      }).toList();
    } catch (_) {
      return items.map((item) {
        return <String, dynamic>{
          ...item,
          '_chat_summary_failed': item['company_id'] != null,
        };
      }).toList();
    }
  }

  String _lastActivity(Map<String, dynamic> item) {
    if (item['company_id'] == null) {
      return '—';
    }

    if (item['_chat_summary_failed'] == true) {
      return 'Gagal memuat';
    }

    if (item['_chat_summary_supported'] == false) {
      return 'Format belum dikenali';
    }

    final summary = item['_chat_summary'];

    if (summary == null) return '—';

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

      final parts = [
        message,
        if (date != null) _formatDate(date),
      ].where((item) => item.isNotEmpty).toList();

      return parts.isEmpty ? 'Format belum dikenali' : parts.join('\n');
    }

    return 'Format belum dikenali';
  }

  // ==========================================
  // LOAD DATA DAN PAGINATION
  // ==========================================

  Future<void> _loadPage(
    bool isLead, {
    bool more = false,
    bool silent = false,
  }) async {
    if (!mounted) return;

    final state = isLead ? _leads : _deals;

    if ((more || silent) && (state.loading || state.loadingMore)) {
      return;
    }

    if (more && state.cursor == null) {
      return;
    }

    final request = ++state.request;
    final cursor = more ? state.cursor : null;

    setState(() {
      state.error = null;
      state.failedMore = false;

      state.loading = !more;
      state.loadingMore = more;

      if (!more && !silent) {
        state.items = [];
        state.cursor = null;
        state.pages = 0;
      }
    });

    try {
      final Map<String, dynamic> response;

      if (isLead) {
        response = await PeluangService.fetchLeads(
          stage: selectedLeadStage == 'all' ? null : selectedLeadStage,

          productLine: selectedProductLine == 'all'
              ? null
              : selectedProductLine,

          cursor: cursor,
          limit: _limit,
        );
      } else {
        response = await PeluangService.fetchDeals(
          pipelineId: selectedPipelineId,
          stageId: selectedStageId,

          // FILTER PELUANG MILIK USER LOGIN
          mine: viewMode == 'Peluang saya',

          cursor: cursor,
          limit: _limit,
        );
      }

      if (!mounted || request != state.request) {
        return;
      }

      final results = PeluangService.asList(response['items']);

      final enriched = await _attachChatSummary(results);

      if (!mounted || request != state.request) {
        return;
      }

      final merged = <String, Map<String, dynamic>>{};

      if (more) {
        for (final item in state.items) {
          merged[item['id'].toString()] = item;
        }
      }

      final previousLength = merged.length;

      for (final item in enriched) {
        if (item['id'] != null) {
          merged[item['id'].toString()] = item;
        }
      }

      final nextCursor = _id(response['next_cursor']);

      final hasNewItems = !more || merged.length > previousLength;

      setState(() {
        state.items = merged.values.toList();

        state.cursor =
            nextCursor != null &&
                nextCursor != cursor &&
                results.isNotEmpty &&
                hasNewItems
            ? nextCursor
            : null;

        state.pages = more ? state.pages + 1 : 1;

        if (isLead) {
          leadCounts = _map(response['counts']);
        }
      });
    } catch (error) {
      if (mounted && request == state.request) {
        setState(() {
          state.error = _error(error);
          state.failedMore = more;
        });
      }
    } finally {
      if (mounted && request == state.request) {
        setState(() {
          state.loading = false;
          state.loadingMore = false;
        });
      }
    }
  }

  // ==========================================
  // JUMLAH LEAD DAN LINI
  // ==========================================

  String _leadCount(String stage) {
    if (leadCounts.isEmpty) return '—';

    if (stage == 'all') {
      if (leadCounts['all'] != null) {
        return _count(leadCounts['all']);
      }

      int total = 0;

      for (final key in leadStageLabels.keys) {
        final value = _id(leadCounts[key]);

        if (value == null) return '—';

        total += value;
      }

      return _count(total);
    }

    return _count(leadCounts[stage]);
  }

  String _lineCount(String line) {
    if (line == 'all') {
      return _count(leadReport['companies']);
    }

    final counts = _map(leadReport['product_lines']);

    return _count(counts[line]);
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

            style: const TextStyle(fontSize: 12, color: Colors.red),
          ),

          TextButton(onPressed: retry, child: const Text('Coba lagi')),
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

      child: Text(title, style: const TextStyle(fontSize: 11)),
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

  Widget _badge(String value, {Color color = primaryColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),

      child: Text(
        value,

        style: TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),

      child: ChoiceChip(
        label: Text(
          label,

          style: TextStyle(
            fontSize: 11,

            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),

        selected: selected,
        selectedColor: const Color(0xFFD0F0E8),
        backgroundColor: Colors.white,

        onSelected: _saving ? null : (_) => onTap(),
      ),
    );
  }

  Widget _horizontal(Widget child) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: child,
    );
  }

  Widget _metricGrid(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GridView.count(
          crossAxisCount: constraints.maxWidth >= 850 ? 4 : 2,

          shrinkWrap: true,

          physics: const NeverScrollableScrollPhysics(),

          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.15,

          children: children,
        );
      },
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

  Widget _cellText(dynamic value, {double? width, int maxLines = 4}) {
    return SizedBox(
      width: width,

      child: Text(
        _text(value),
        style: const TextStyle(fontSize: 11),

        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _nameCell(dynamic title, dynamic company) {
    return SizedBox(
      width: 200,

      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            _text(title),

            maxLines: 3,
            overflow: TextOverflow.ellipsis,

            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),

          if (_text(company, '').isNotEmpty)
            Text(
              _text(company),

              maxLines: 2,
              overflow: TextOverflow.ellipsis,

              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
        ],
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

  // ==========================================
  // MUAT LEBIH BANYAK
  // ==========================================

  Widget _loadMore(bool isLead) {
    final state = isLead ? _leads : _deals;

    if (state.cursor == null) {
      if (state.items.isEmpty || state.loading || state.error != null) {
        return const SizedBox.shrink();
      }

      return _empty('Semua hasil telah dimuat.');
    }

    return OutlinedButton(
      onPressed: state.loading || state.loadingMore
          ? null
          : () => _loadPage(isLead, more: true),

      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(40),
        foregroundColor: Colors.grey.shade700,
      ),

      child: state.loadingMore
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

  // ==========================================
  // TAMPILKAN TABEL ATAU PAPAN
  // ==========================================

  Widget _listContent(bool isLead, Widget Function() table) {
    final state = isLead ? _leads : _deals;

    final showBoard =
        !isLead &&
        _isBoardMode &&
        selectedStages.isNotEmpty &&
        state.pages > 0 &&
        !state.loading &&
        state.error == null;

    final initialLoading =
        !isLead && _refreshingDeals && state.pages == 0 && state.error == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        if (state.error != null)
          _errorBox(
            state.error!,
            () => _loadPage(isLead, more: state.failedMore),
          ),

        if ((state.loading || initialLoading) && state.items.isEmpty)
          _loading()
        else if (state.items.isEmpty && state.error == null && !showBoard)
          _card(_empty('Tidak ada data ditemukan.')),

        // PAPAN TETAP TAMPIL MESKIPUN KOSONG
        if (state.items.isNotEmpty || showBoard) table(),

        const SizedBox(height: 16),

        _loadMore(isLead),
      ],
    );
  }

  Widget _pageScroll({
    required String keyName,
    required Future<void> Function() onRefresh,
    required List<Widget> children,
  }) {
    return RefreshIndicator(
      color: primaryColor,
      onRefresh: onRefresh,

      child: SingleChildScrollView(
        key: PageStorageKey(keyName),

        physics: const AlwaysScrollableScrollPhysics(),

        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: children,
        ),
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

            tabs: const [
              Tab(text: 'Daftar peluang'),
              Tab(text: 'Alur per tahap'),
            ],
          ),
        ),

        if (_saving) const LinearProgressIndicator(color: primaryColor),

        Expanded(
          child: TabBarView(
            controller: _tabController,

            children: [_buildDaftarPeluangTab(), _buildAlurPerTahapTab()],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 1: DAFTAR PELUANG
  // ==========================================

  Widget _buildDaftarPeluangTab() {
    return _pageScroll(
      keyName: 'daftar_peluang',
      onRefresh: () => _refreshDeals(),

      children: [
        Text(
          'Pantau peluang penjualan per tahap. '
          'Klik Detail untuk melihat chat terakhir, '
          'draft, dan aktivitas.',

          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),

        const SizedBox(height: 16),

        if (dealReportError != null)
          _errorBox('Statistik: $dealReportError', _loadDealReport),

        // ==================================
        // METRIK DINAMIS
        // ==================================
        _metricGrid([
          Metric(
            title: 'Peluang terbuka',

            value: _count(dealReport['open_deals']),

            detail:
                '${_count(dealReport['won_deals'])} menang • '
                '${_count(dealReport['lost_deals'])} batal',
          ),

          Metric(
            title: 'Pipeline',

            value: _money(dealReport['pipeline_one_time']),

            detail: '${_money(dealReport['weighted_pipeline'])} tertimbang',
          ),

          Metric(
            title: 'MRR (menang)',

            value: _money(dealReport['mrr']),

            detail: '${_money(dealReport['won_recurring'])} recurring',
          ),

          Metric(
            title: 'Perlu ditindak',

            value: _count(dealReport['stale_open_deals']),

            detail: 'tanpa aktivitas 14 hari',
          ),
        ]),

        const SizedBox(height: 16),

        if (pipelineError != null)
          _errorBox('Pipeline: $pipelineError', () => _refreshDeals()),

        // DROPDOWN PIPELINE
        _buildPipelineDropdown(),

        const SizedBox(height: 10),

        // DROPDOWN TAHAP
        _buildStageDropdown(),

        const SizedBox(height: 12),

        // MODE TAMPILAN
        _buildViewSelector(),

        const SizedBox(height: 10),

        // TAMBAH PELUANG
        Align(
          alignment: Alignment.centerRight,

          child: _primaryButton(
            '+ Peluang',

            _saving ||
                    _refreshingDeals ||
                    selectedPipelineId == null ||
                    selectedStages.isEmpty
                ? null
                : _showCreateDeal,
          ),
        ),

        const SizedBox(height: 12),

        // ==================================
        // TABEL, PAPAN, PELUANG SAYA
        // ==================================
        _listContent(false, () {
          if (_isBoardMode && selectedStages.isNotEmpty) {
            return _buildKanban();
          }

          return _buildDealTable();
        }),
      ],
    );
  }

  // ==========================================
  // PILIH MODE TAMPILAN
  // ==========================================

  Widget _buildViewSelector() {
    const modes = ['Tabel', 'Papan', 'Peluang saya'];

    return Row(
      children: modes.map((mode) {
        final selected = viewMode == mode;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: mode == modes.last ? 0 : 6),

            child: OutlinedButton(
              onPressed: _saving
                  ? null
                  : () {
                      if (viewMode == mode) return;

                      final previousMine = viewMode == 'Peluang saya';

                      final nextMine = mode == 'Peluang saya';

                      setState(() {
                        viewMode = mode;
                      });

                      // HANYA AMBIL ULANG JIKA
                      // FILTER USER BERUBAH
                      if (previousMine != nextMine) {
                        _loadPage(false);
                      }
                    },

              style: OutlinedButton.styleFrom(
                backgroundColor: selected
                    ? const Color(0xFFD0F0E8)
                    : Colors.white,

                foregroundColor: selected ? primaryColor : Colors.grey.shade800,

                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 10,
                ),

                minimumSize: const Size.fromHeight(36),

                side: BorderSide(
                  color: selected ? primaryColor : Colors.grey.shade300,
                ),

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
              ),

              child: Text(
                mode,

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 11,

                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ==========================================
  // DROPDOWN PIPELINE
  // ==========================================

  Widget _buildPipelineDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),

        border: Border.all(color: Colors.grey.shade300),
      ),

      child: DropdownButton<int>(
        isExpanded: true,
        underline: const SizedBox.shrink(),

        hint: Text(_refreshingDeals ? 'Memuat pipeline...' : 'Pilih pipeline'),

        value: selectedPipelineId,

        items: pipelines.map((pipeline) {
          return DropdownMenuItem<int>(
            value: _id(pipeline['id']),

            child: Text(
              _text(pipeline['name']),

              style: const TextStyle(fontSize: 13),
            ),
          );
        }).toList(),

        onChanged: _saving || pipelines.isEmpty
            ? null
            : (value) {
                if (selectedPipelineId == value) {
                  return;
                }

                setState(() {
                  selectedPipelineId = value;
                  selectedStageId = null;
                });

                _loadPage(false);
              },
      ),
    );
  }

  // ==========================================
  // DROPDOWN TAHAP
  // ==========================================

  Widget _buildStageDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),

        border: Border.all(color: Colors.grey.shade300),
      ),

      child: DropdownButton<int>(
        isExpanded: true,
        underline: const SizedBox.shrink(),

        value: selectedStageId,

        hint: const Text('Semua tahap', style: TextStyle(fontSize: 12)),

        items: [
          const DropdownMenuItem<int>(
            value: null,

            child: Text('Semua tahap', style: TextStyle(fontSize: 12)),
          ),

          ...selectedStages.map((stage) {
            return DropdownMenuItem<int>(
              value: _id(stage['id']),

              child: Text(
                _text(stage['label']),

                style: const TextStyle(fontSize: 12),
              ),
            );
          }),
        ],

        onChanged: _saving || selectedStages.isEmpty
            ? null
            : (value) {
                if (selectedStageId == value) {
                  return;
                }

                setState(() {
                  selectedStageId = value;
                });

                _loadPage(false);
              },
      ),
    );
  }

  // ==========================================
  // NILAI PELUANG
  // ==========================================

  String _dealValue(Map<String, dynamic> deal) {
    final currency = _text(deal['currency'], 'IDR');

    final oneTime = _money(deal['one_time_value'], currency: currency);

    final recurring = _number(deal['recurring_value']);

    if (recurring != null && recurring != 0) {
      return '$oneTime\n'
          '${_money(recurring, currency: currency)} recurring';
    }

    return oneTime;
  }

  // ==========================================
  // TABEL PELUANG
  // ==========================================

  Widget _buildDealTable() {
    return _card(
      _horizontal(
        DataTable(
          columnSpacing: 18,
          dataRowMinHeight: 70,
          dataRowMaxHeight: 120,

          columns: [
            _column('Peluang'),
            _column('Lini'),
            _column('Nilai'),
            _column('Tahap'),
            _column('Status'),
            _column('Langkah berikut'),
            _column('Terakhir'),
            _column('Aksi'),
          ],

          rows: _deals.items.map((deal) {
            return DataRow(
              cells: [
                // PELUANG
                DataCell(
                  _nameCell(deal['name'], deal['company']),

                  onTap: () => _showDealDetail(deal),
                ),

                // LINI
                DataCell(_badge(_productLabel(deal['product_line']))),

                // NILAI
                DataCell(_cellText(_dealValue(deal), width: 135)),

                // TAHAP
                DataCell(_cellText(deal['stage'], width: 110)),

                // STATUS
                DataCell(_badge(_dealStatus(deal['status']))),

                // LANGKAH BERIKUT
                DataCell(_cellText(deal['next_action'], width: 180)),

                // TERAKHIR
                DataCell(_cellText(_lastActivity(deal), width: 160)),

                // DETAIL
                DataCell(_actionButton('Detail', () => _showDealDetail(deal))),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // PAPAN DAN PELUANG SAYA VERTIKAL
  // ==========================================

  Widget _buildKanban() {
    final stages = selectedStages.where((stage) {
      return selectedStageId == null || _id(stage['id']) == selectedStageId;
    }).toList();

    final hasMore = _deals.cursor != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        if (hasMore)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),

            child: Text(
              'Jumlah berdasarkan peluang yang '
              'telah dimuat.',

              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ),

        // SELURUH TAHAP DISUSUN KE BAWAH
        ...stages.map((stage) {
          final stageId = _id(stage['id']);

          final deals = _deals.items
              .where((deal) => _id(deal['stage_id']) == stageId)
              .toList();

          return Container(
            width: double.infinity,

            margin: const EdgeInsets.only(bottom: 10),

            decoration: BoxDecoration(
              color: Colors.white,

              borderRadius: BorderRadius.circular(10),

              border: Border.all(color: Colors.grey.shade200),
            ),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,

              children: [
                // ==================================
                // JUDUL TAHAP
                // ==================================

                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),

                  child: Text(
                    '${_text(stage['label'])} '
                    '(${deals.length})',

                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),

                Divider(height: 1, color: Colors.grey.shade200),

                // ==================================
                // TAHAP KOSONG
                // ==================================
                if (deals.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 26,
                      horizontal: 12,
                    ),

                    child: Center(
                      child: Text(
                        hasMore ? 'Belum ada data yang dimuat' : 'Kosong',

                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ),

                // ==================================
                // DAFTAR PELUANG PER TAHAP
                // ==================================
                ...deals.asMap().entries.map((entry) {
                  final index = entry.key;
                  final deal = entry.value;

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),

                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,

                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,

                                children: [
                                  // NAMA PELUANG
                                  Text(
                                    _text(deal['name']),

                                    style: const TextStyle(
                                      fontSize: 12,

                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),

                                  const SizedBox(height: 5),

                                  // PERUSAHAAN DAN NILAI
                                  Text(
                                    '${_text(deal['company'])}'
                                    ' · ${_dealValue(deal)}',

                                    style: TextStyle(
                                      fontSize: 11,

                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 10),

                            // TOMBOL BUKA
                            OutlinedButton(
                              onPressed: () => _showDealDetail(deal),

                              style: OutlinedButton.styleFrom(
                                foregroundColor: primaryColor,

                                visualDensity: VisualDensity.compact,

                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),

                                side: BorderSide(color: Colors.grey.shade300),

                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),

                              child: const Text(
                                'Buka',

                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (index < deals.length - 1)
                        Divider(height: 1, color: Colors.grey.shade200),
                    ],
                  );
                }),
              ],
            ),
          );
        }),
      ],
    );
  }

  // ==========================================
  // TAB 2: ALUR PER TAHAP
  // ==========================================

  Widget _buildAlurPerTahapTab() {
    return _pageScroll(
      keyName: 'alur_per_tahap',
      onRefresh: () => _refreshLeads(),

      children: [
        Text(
          'Daftar calon pelanggan yang sedang '
          'ditindaklanjuti. Klik Detail untuk melihat '
          'chat terakhir, draft siap kirim, dan '
          'langkah berikutnya.',

          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),

        const SizedBox(height: 16),

        if (leadReportError != null)
          _errorBox('Statistik: $leadReportError', _loadLeadReport),

        // ==================================
        // METRIK ALUR PER TAHAP
        // ==================================
        _metricGrid([
          Metric(
            title: 'Lead terbuka',

            value: _count(leadReport['open_leads']),

            detail:
                '${_count(leadReport['won_leads'])} menang • '
                '${_count(leadReport['lost_leads'])} batal',
          ),

          Metric(
            title: 'Tindak lanjut lewat',

            value: _count(leadReport['overdue_followups']),

            detail: leadReport['overdue_followups'] == null
                ? '—'
                : _number(leadReport['overdue_followups']) == 0
                ? 'tidak ada'
                : 'perlu ditindaklanjuti',
          ),

          Metric(
            title: 'Perusahaan',

            value: _count(leadReport['companies']),

            detail: 'prospek terdata',
          ),

          Metric(
            title: 'Bukti terkumpul',

            value: _count(leadReport['evidence']),

            detail: 'sumber riset',
          ),
        ]),

        const SizedBox(height: 16),

        // SEBARAN PER TAHAP
        _buildStageDistribution(),

        const SizedBox(height: 16),

        // SEBARAN PRIORITAS
        _buildPriorityDistribution(),

        const SizedBox(height: 12),

        // FILTER LINI
        _buildProductFilters(),

        const SizedBox(height: 6),

        // FILTER STATUS
        _buildLeadStageFilters(),

        const SizedBox(height: 12),

        // TABEL PROSPEK
        _listContent(true, _buildLeadTable),
      ],
    );
  }

  // ==========================================
  // SEBARAN PER TAHAP
  // ==========================================

  Widget _buildStageDistribution() {
    final stages = _list(leadReport['stages']);

    return _card(
      Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const Text(
              'Sebaran per tahap',

              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            if (stages.isEmpty)
              _empty('Data sebaran belum tersedia.')
            else
              Table(
                columnWidths: const {
                  0: FlexColumnWidth(2),
                  1: FlexColumnWidth(1),
                  2: FlexColumnWidth(1),
                },

                children: [
                  const TableRow(
                    children: [
                      Padding(
                        padding: EdgeInsets.only(bottom: 8),

                        child: Text(
                          'Tahap',

                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        'Prospek',

                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      Text(
                        'Rata skor',

                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  ...stages.map(
                    (stage) => TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),

                          child: Text(
                            _leadStageLabel(stage['stage']),

                            style: const TextStyle(
                              fontSize: 12,

                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),

                          child: _cellText(_count(stage['leads'])),
                        ),

                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),

                          child: _cellText(stage['avg_score']),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // SEBARAN PRIORITAS
  // ==========================================

  Widget _buildPriorityDistribution() {
    final bands = _map(leadReport['bands']);

    final keys = <String>{...priorityLabels.keys, ...bands.keys};

    return _card(
      Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Sebaran prioritas',

                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),

                // ==================================
                // PINDAH KE PROSPEK PERUSAHAAN
                // ==================================
                _actionButton('Lihat prospek', _openProspekPerusahaan),
              ],
            ),

            const SizedBox(height: 10),

            ...keys.map(
              (key) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),

                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,

                  children: [
                    Text(
                      _priorityLabel(key),

                      style: const TextStyle(
                        fontSize: 13,

                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    _badge(_count(bands[key]), color: _priorityColor(key)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // FILTER LINI PRODUK
  // ==========================================

  Widget _buildProductFilters() {
    final lines = _map(leadReport['product_lines']);

    final keys = <String>{...productLabels.keys, ...lines.keys};

    return _horizontal(
      Row(
        children: [
          _chip(
            'Semua lini ${_lineCount('all')}',

            selectedProductLine == 'all',

            () => _changeProductLine('all'),
          ),

          ...keys.map(
            (line) => _chip(
              '${_productLabel(line)} '
              '${_lineCount(line)}',

              selectedProductLine == line,

              () => _changeProductLine(line),
            ),
          ),
        ],
      ),
    );
  }

  void _changeProductLine(String line) {
    if (_saving || selectedProductLine == line) {
      return;
    }

    setState(() {
      selectedProductLine = line;
    });

    _loadPage(true);
  }

  // ==========================================
  // FILTER STATUS LEAD
  // ==========================================

  Widget _buildLeadStageFilters() {
    return _horizontal(
      Row(
        children: [
          _chip(
            'Semua ${_leadCount('all')}',

            selectedLeadStage == 'all',

            () => _changeLeadFilter('all'),
          ),

          ...leadStageLabels.entries.map(
            (entry) => _chip(
              '${entry.value} '
              '${_leadCount(entry.key)}',

              selectedLeadStage == entry.key,

              () => _changeLeadFilter(entry.key),
            ),
          ),
        ],
      ),
    );
  }

  void _changeLeadFilter(String stage) {
    if (_saving || selectedLeadStage == stage) {
      return;
    }

    setState(() {
      selectedLeadStage = stage;
    });

    _loadPage(true);
  }

  // ==========================================
  // TABEL LEAD CRM
  // ==========================================

  Widget _buildLeadTable() {
    return _card(
      _horizontal(
        DataTable(
          columnSpacing: 18,
          dataRowMinHeight: 92,
          dataRowMaxHeight: 140,

          columns: [
            _column('Prospek'),
            _column('Produk'),
            _column('Lini'),
            _column('Skor'),
            _column('Tahap'),
            _column('Terakhir'),
            _column('Aksi'),
          ],

          rows: _leads.items.map((lead) {
            final stage = _text(lead['stage'], '');

            return DataRow(
              cells: [
                // PROSPEK
                DataCell(
                  _nameCell(lead['title'], lead['company']),

                  onTap: () => _showLeadDetail(lead),
                ),

                // PRODUK
                DataCell(_cellText(lead['product'], width: 110)),

                // LINI
                DataCell(_badge(_productLabel(lead['product_line']))),

                // SKOR
                DataCell(
                  _badge(
                    '${_count(lead['score'])} · '
                    '${_priorityLabel(lead['score_band'])}',

                    color: _priorityColor(lead['score_band']),
                  ),
                ),

                // TAHAP
                DataCell(
                  SizedBox(
                    width: 150,

                    child: DropdownButton<String>(
                      isExpanded: true,

                      underline: const SizedBox.shrink(),

                      value: leadStageLabels.containsKey(stage) ? stage : null,

                      hint: Text(_leadStageLabel(stage)),

                      items: leadStageLabels.entries.map((entry) {
                        return DropdownMenuItem(
                          value: entry.key,

                          child: Text(
                            entry.value,

                            style: const TextStyle(fontSize: 12),
                          ),
                        );
                      }).toList(),

                      onChanged: _saving
                          ? null
                          : (value) {
                              if (value != null && value != stage) {
                                _updateLeadStage(lead, value);
                              }
                            },
                    ),
                  ),
                ),

                // TERAKHIR
                DataCell(_cellText(_lastActivity(lead), width: 160)),

                // AKSI
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,

                    children: [
                      _actionButton('Detail', () => _showLeadDetail(lead)),

                      _actionButton(
                        'Jadi deal',

                        _saving || lead['company_id'] == null
                            ? null
                            : () => _convertLead(lead),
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

  Widget _detailSection(String title, dynamic data) {
    final empty =
        data == null ||
        (data is List && data.isEmpty) ||
        (data is Map && data.isEmpty);

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,

      title: Text(
        title,

        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      ),

      children: [
        Align(
          alignment: Alignment.centerLeft,

          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),

            child: SelectableText(
              empty
                  ? 'Belum ada data.'
                  : data is String
                  ? data
                  : _json(data),

              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // DETAIL PELUANG
  // ==========================================

  Future<void> _showDealDetail(Map<String, dynamic> deal) async {
    if (!mounted) return;

    final dealId = _id(deal['id']);

    if (dealId == null) {
      _notify('ID peluang tidak tersedia.');
      return;
    }

    final future = PeluangService.fetchDealDetail(dealId);

    Map<String, dynamic>? latestDeal;

    final moveStage = await showDialog<bool>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: const Text('Detail Peluang'),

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

                    style: const TextStyle(color: Colors.red),
                  );
                }

                final response = snapshot.data ?? {};

                final detail = response['deal'] is Map
                    ? _map(response['deal'])
                    : response;

                final data = <String, dynamic>{...deal, ...detail};

                latestDeal = data;

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      _detailItem('Nama peluang', data['name']),

                      _detailItem('Perusahaan', data['company']),

                      _detailItem(
                        'Lini produk',

                        _productLabel(data['product_line']),
                      ),

                      _detailItem('Pipeline', data['pipeline']),

                      _detailItem('Tahap', data['stage']),

                      _detailItem('Status', _dealStatus(data['status'])),

                      _detailItem(
                        'Probabilitas',

                        data['probability'] == null
                            ? '—'
                            : '${data['probability']}%',
                      ),

                      _detailItem(
                        'Nilai sekali bayar',

                        _money(
                          data['one_time_value'],

                          currency: _text(data['currency'], 'IDR'),
                        ),
                      ),

                      _detailItem(
                        'Nilai recurring',

                        _money(
                          data['recurring_value'],

                          currency: _text(data['currency'], 'IDR'),
                        ),
                      ),

                      _detailItem(
                        'Interval pembayaran',
                        data['billing_interval'],
                      ),

                      _detailItem('Nama kontak', data['contact_name']),

                      _detailItem('Nomor telepon', data['contact_phone']),

                      _detailItem('WhatsApp', data['contact_whatsapp']),

                      _detailItem('Email', data['contact_email']),

                      _detailItem('Langkah berikut', data['next_action']),

                      _detailItem(
                        'Jadwal tindak lanjut',

                        _formatDate(data['next_action_at']),
                      ),

                      _detailItem('Chat terakhir', _lastActivity(data)),

                      _detailItem('Alasan batal', data['lost_reason']),

                      const Divider(),

                      _detailSection('Draft pesan', data['draft']),

                      _detailSection('Produk dan paket', data['line_items']),

                      _detailSection('Aktivitas', data['activities']),
                    ],
                  ),
                );
              },
            ),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),

              child: const Text('Tutup'),
            ),

            _primaryButton(
              'Ubah tahap',

              _saving ? null : () => Navigator.pop(ctx, true),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    if (moveStage == true) {
      if (latestDeal == null) {
        _notify('Detail peluang belum berhasil dimuat.');

        return;
      }

      await _showMoveDealStage(latestDeal!);
    }
  }

  // ==========================================
  // DETAIL LEAD CRM
  // ==========================================

  Future<void> _showLeadDetail(Map<String, dynamic> lead) async {
    if (!mounted) return;

    final leadId = _id(lead['id']);

    if (leadId == null) {
      _notify('ID prospek tidak tersedia.');
      return;
    }

    final future = PeluangService.fetchLeadDetail(leadId);

    await showDialog<void>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: const Text('Detail Prospek'),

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

                    style: const TextStyle(color: Colors.red),
                  );
                }

                final response = snapshot.data ?? {};

                final detail = response['lead'] is Map
                    ? _map(response['lead'])
                    : response;

                final data = {...lead, ...detail};

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      _detailItem('Judul prospek', data['title']),

                      _detailItem('Perusahaan', data['company']),

                      _detailItem('Produk', data['product']),

                      _detailItem(
                        'Lini produk',

                        _productLabel(data['product_line']),
                      ),

                      _detailItem('Skor', data['score']),

                      _detailItem(
                        'Prioritas',

                        _priorityLabel(data['score_band']),
                      ),

                      _detailItem('Tahap', _leadStageLabel(data['stage'])),

                      _detailItem('Sumber', data['source']),

                      _detailItem('Catatan', data['notes']),

                      _detailItem('Chat terakhir', _lastActivity(data)),

                      _detailItem(
                        'Tanggal dibuat',

                        _formatDate(data['created_at']),
                      ),

                      const Divider(),

                      _detailSection(
                        'Informasi tambahan dari server',
                        response,
                      ),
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
  // HELPER KONFIRMASI
  // ==========================================

  Future<bool> _confirm({
    required String title,
    required String message,
    String button = 'Lanjutkan',
  }) async {
    if (!mounted) return false;

    final result = await showDialog<bool>(
      context: context,

      builder: (ctx) => AlertDialog(
        title: Text(title),

        content: Text(message),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),

            child: const Text('Batal'),
          ),

          _primaryButton(button, () => Navigator.pop(ctx, true)),
        ],
      ),
    );

    return result == true;
  }

  // ==========================================
  // HELPER SIMPAN KE SERVER
  // ==========================================

  Future<void> _saveChange(
    Future<void> Function() operation,
    String successMessage,
  ) async {
    if (!mounted || _saving) return;

    setState(() => _saving = true);

    try {
      await operation();

      if (!mounted) return;

      _notify(successMessage);

      await Future.wait<void>([
        _loadDealReport(),
        _loadLeadReport(),
        _loadPage(false),
        _loadPage(true),
      ]);
    } catch (error) {
      if (!mounted) return;

      _notify(
        'Perubahan belum dapat dikonfirmasi: '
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

  // ==========================================
  // UBAH TAHAP LEAD
  // ==========================================

  Future<void> _updateLeadStage(Map<String, dynamic> lead, String stage) async {
    if (_saving) return;

    final leadId = _id(lead['id']);

    if (leadId == null) {
      _notify('ID prospek tidak tersedia.');
      return;
    }

    final confirmed = await _confirm(
      title: 'Ubah Tahap Prospek',

      message:
          'Ubah tahap ${_text(lead['title'])} '
          'menjadi ${_leadStageLabel(stage)}?',

      button: 'Simpan',
    );

    if (!mounted || !confirmed || _saving) {
      return;
    }

    await _saveChange(() async {
      await PeluangService.updateLeadStage(leadId: leadId, stage: stage);
    }, 'Tahap prospek berhasil diperbarui.');
  }

  // ==========================================
  // KONVERSI LEAD MENJADI DEAL
  // ==========================================

  Future<void> _convertLead(Map<String, dynamic> lead) async {
    if (_saving) return;

    final leadId = _id(lead['id']);

    if (leadId == null) {
      _notify('ID prospek tidak tersedia.');
      return;
    }

    if (lead['company_id'] == null) {
      _notify('Prospek belum memiliki perusahaan.');

      return;
    }

    final existing = _deals.items.any((deal) => _id(deal['lead_id']) == leadId);

    if (existing) {
      _notify(
        'Prospek ini sudah memiliki peluang '
        'pada daftar yang dimuat.',
      );

      return;
    }

    final confirmed = await _confirm(
      title: 'Jadikan Peluang',

      message:
          'Ubah prospek ${_text(lead['title'])} '
          'menjadi peluang penjualan?\n\n'
          'Pastikan prospek belum memiliki deal '
          'agar tidak terjadi duplikasi.',

      button: 'Jadi deal',
    );

    if (!mounted || !confirmed || _saving) {
      return;
    }

    await _saveChange(() async {
      await PeluangService.convertLead(leadId: leadId);
    }, 'Permintaan konversi berhasil diproses.');
  }

  // ==========================================
  // PINDAH TAHAP PELUANG
  // ==========================================

  Future<void> _showMoveDealStage(Map<String, dynamic> deal) async {
    if (!mounted || _saving) return;

    final dealId = _id(deal['id']);
    final pipelineId = _id(deal['pipeline_id']);

    final stages = _stagesFor(pipelineId);

    if (dealId == null || stages.isEmpty) {
      _notify('ID peluang atau tahapan tidak tersedia.');

      return;
    }

    int? stageId = _id(deal['stage_id']);

    if (!stages.any((stage) => _id(stage['id']) == stageId)) {
      stageId = _id(stages.first['id']);
    }

    String note = '';
    String reason = '';

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,

      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, updateDialog) {
            final selected = stages.firstWhere(
              (stage) => _id(stage['id']) == stageId,

              orElse: () => <String, dynamic>{},
            );

            final isLost = selected['is_lost'] == true;

            return AlertDialog(
              title: const Text('Ubah Tahap Peluang'),

              content: SingleChildScrollView(
                child: Form(
                  key: formKey,

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      Text(_text(deal['name'])),

                      const SizedBox(height: 16),

                      DropdownButtonFormField<int>(
                        initialValue: stageId,
                        isExpanded: true,

                        decoration: _inputDecoration('Tahap'),

                        items: stages.map((stage) {
                          return DropdownMenuItem<int>(
                            value: _id(stage['id']),

                            child: Text(_text(stage['label'])),
                          );
                        }).toList(),

                        onChanged: (value) {
                          updateDialog(() {
                            stageId = value;
                          });
                        },

                        validator: (value) {
                          return value == null ? 'Pilih tahap' : null;
                        },
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        maxLines: 3,

                        decoration: _inputDecoration('Catatan (opsional)'),

                        onChanged: (value) {
                          note = value;
                        },
                      ),

                      if (isLost) ...[
                        const SizedBox(height: 12),

                        TextFormField(
                          initialValue: reason,

                          maxLines: 3,

                          decoration: _inputDecoration('Alasan batal'),

                          onChanged: (value) {
                            reason = value;
                          },

                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Alasan wajib diisi';
                            }

                            return null;
                          },
                        ),
                      ],
                    ],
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
                    'stage_id': stageId,
                    'note': note,

                    'lost_reason': isLost ? reason : null,
                  });
                }),
              ],
            );
          },
        );
      },
    );

    if (!mounted || result == null || _saving) {
      return;
    }

    final newStageId = _id(result['stage_id']);

    if (newStageId == null || newStageId == _id(deal['stage_id'])) {
      return;
    }

    await _saveChange(() async {
      await PeluangService.moveDealStage(
        dealId: dealId,
        stageId: newStageId,

        note: result['note']?.toString(),

        lostReason: result['lost_reason']?.toString(),
      );
    }, 'Tahap peluang berhasil diperbarui.');
  }

  // ==========================================
  // PENCARIAN DAN PEMILIHAN PERUSAHAAN
  // ==========================================

  Future<Map<String, dynamic>?> _pickCompany() async {
    if (!mounted) return null;

    String query = '';

    var future = PeluangService.fetchCompanies(limit: 30);

    return showDialog<Map<String, dynamic>>(
      context: context,

      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, updateDialog) {
            void search() {
              updateDialog(() {
                future = PeluangService.fetchCompanies(query: query, limit: 30);
              });
            }

            return AlertDialog(
              title: const Text('Pilih Perusahaan'),

              content: SizedBox(
                width: double.maxFinite,
                height: 350,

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

                    const SizedBox(height: 8),

                    const Text(
                      'Cari untuk menampilkan perusahaan '
                      'lain yang belum terlihat.',

                      style: TextStyle(fontSize: 11),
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
                            return _errorBox(_error(snapshot.error!), search);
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

                                    fontWeight: FontWeight.w600,
                                  ),
                                ),

                                subtitle: Text(
                                  _productLabel(company['product_line']),
                                ),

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
  // TAMBAH PELUANG
  // ==========================================

  Future<void> _showCreateDeal() async {
    if (!mounted || _saving) return;

    final pipelineId = selectedPipelineId;

    final stages = _stagesFor(pipelineId)
        .where((stage) => stage['is_won'] != true && stage['is_lost'] != true)
        .toList();

    if (pipelineId == null || stages.isEmpty) {
      _notify('Pipeline atau tahapan belum tersedia.');

      return;
    }

    // PILIH PERUSAHAAN
    final company = await _pickCompany();

    if (!mounted) return;

    if (company == null || _saving) {
      return;
    }

    final companyId = _id(company['id']);

    if (companyId == null) {
      _notify('ID perusahaan tidak tersedia.');

      return;
    }

    final formKey = GlobalKey<FormState>();

    String name = _text(company['name'], '');

    int? stageId = _id(stages.first['id']);

    if (stages.any((stage) => _id(stage['id']) == selectedStageId)) {
      stageId = selectedStageId;
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: const Text('Tambah Peluang'),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: Form(
                key: formKey,

                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    _detailItem('Perusahaan', company['name']),

                    _detailItem(
                      'Lini produk',

                      _productLabel(company['product_line']),
                    ),

                    _detailItem('Pipeline', _pipelineName(pipelineId)),

                    const SizedBox(height: 8),

                    TextFormField(
                      initialValue: name,

                      decoration: _inputDecoration('Nama peluang'),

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

                    DropdownButtonFormField<int>(
                      initialValue: stageId,

                      isExpanded: true,

                      decoration: _inputDecoration('Tahap'),

                      items: stages.map((stage) {
                        return DropdownMenuItem<int>(
                          value: _id(stage['id']),

                          child: Text(_text(stage['label'])),
                        );
                      }).toList(),

                      onChanged: (value) {
                        stageId = value;
                      },

                      validator: (value) {
                        return value == null ? 'Pilih tahap' : null;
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

              Navigator.pop(ctx, {'name': name.trim(), 'stage_id': stageId});
            }),
          ],
        );
      },
    );

    if (!mounted || result == null || _saving) {
      return;
    }

    final newStageId = _id(result['stage_id']);

    if (newStageId == null) return;

    await _saveChange(() async {
      await PeluangService.createDeal(
        name: _text(result['name'], ''),
        companyId: companyId,
        pipelineId: pipelineId,
        stageId: newStageId,
      );
    }, 'Peluang berhasil ditambahkan.');
  }
}
