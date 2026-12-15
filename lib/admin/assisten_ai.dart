import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../services/ai_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

// ==========================================
// HELPER DATA
// ==========================================

String _text(dynamic value, [String fallback = '—']) {
  final result = value?.toString().trim() ?? '';
  return result.isEmpty ? fallback : result;
}

Map<String, dynamic> _map(dynamic value) {
  return value is Map ? Map<String, dynamic>.from(value) : {};
}

int? _id(dynamic value) {
  return int.tryParse(value?.toString() ?? '');
}

String _count(dynamic value) {
  if (value is! num || !value.isFinite) return '—';

  return value.toInt().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
}

String _money(dynamic value) {
  final number = num.tryParse(value?.toString() ?? '');

  if (number == null || !number.isFinite) {
    return '—';
  }

  return 'Rp ${_count(number.round())}';
}

String _error(Object error) {
  return ConversationStore.describeError(error);
}

InputDecoration _inputDecoration(String label) {
  return InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
  );
}

// ==========================================
// HALAMAN TANYA ASISTEN AI
// ==========================================

class TanyaAsistenAIPage extends StatefulWidget {
  const TanyaAsistenAIPage({super.key});

  @override
  State<TanyaAsistenAIPage> createState() => _TanyaAsistenAIPageState();
}

class _TanyaAsistenAIPageState extends State<TanyaAsistenAIPage>
    with WidgetsBindingObserver {
  final TextEditingController _queryController = TextEditingController();

  Timer? _refreshTimer;

  String activeMode = 'None';

  bool isLoading = false;
  bool isDraftLoading = true;
  bool _busy = false;
  bool _draftFetching = false;

  String? aiAnswer;
  Map<String, dynamic>? aiResponse;

  String? queryError;
  String? draftError;

  String selectedSimKlinik = 'Semua';

  Map<String, dynamic> dailyBrief = {};

  List<Map<String, dynamic>> apiNextActions = [];
  List<Map<String, dynamic>> draftList = [];

  int _draftRequest = 0;

  static const List<String> filters = [
    'Semua',
    'SIM Klinik',
    'SIMRS',
    'PilarHR',
    'PilarPOS',
    'Lainnya',
  ];

  // ==========================================
  // INITIAL FETCH DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    loadAllBackendData();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted &&
          TickerMode.valuesOf(context).enabled &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          !_busy &&
          !isLoading) {
        loadAllBackendData();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        !_busy &&
        !isLoading &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      loadAllBackendData();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    _queryController.dispose();

    super.dispose();
  }

  void _notify(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: primaryColor),
    );
  }

  // ==========================================
  // AMBIL DATA ASLI BACKEND
  // ==========================================

  Future<void> loadAllBackendData() async {
    if (!mounted || _busy) return;

    await Future.wait<void>([
      _loadDrafts(),

      if (!isLoading && activeMode == 'Brief') _loadBriefHarian(silent: true),

      if (!isLoading && activeMode == 'NextActions')
        _loadNextActions(silent: true),
    ]);
  }

  Future<void> _loadDrafts({bool force = false}) async {
    if (!mounted || (_draftFetching && !force)) {
      return;
    }

    final request = ++_draftRequest;

    _draftFetching = true;

    if (draftList.isEmpty) {
      setState(() => isDraftLoading = true);
    }

    try {
      final data = await AiService.fetchRecommendations();

      if (!mounted || request != _draftRequest) {
        return;
      }

      setState(() {
        draftList = data;
        draftError = null;
      });
    } catch (error) {
      if (mounted && request == _draftRequest) {
        setState(() {
          draftError = _error(error);
        });
      }
    } finally {
      if (request == _draftRequest) {
        _draftFetching = false;

        if (mounted) {
          setState(() => isDraftLoading = false);
        }
      }
    }
  }

  // ==========================================
  // TANYA DATA PENJUALAN
  // ==========================================

  Future<void> _submitQuery(String query) async {
    final question = query.trim();

    if (question.isEmpty || isLoading || _busy) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      activeMode = 'Query';
      isLoading = true;
      aiAnswer = null;
      aiResponse = null;
      queryError = null;
    });

    try {
      final response = await AiService.askAi(question);

      final answer = response['answer'];

      if (answer is! String || answer.trim().isEmpty) {
        throw const FormatException('Jawaban AI tidak tersedia.');
      }

      if (!mounted) return;

      setState(() {
        aiAnswer = answer;
        aiResponse = response;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          queryError = _error(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // ==========================================
  // BRIEF HARIAN
  // ==========================================

  Future<void> _loadBriefHarian({bool silent = false}) async {
    if (!mounted || isLoading || _busy) return;

    setState(() {
      activeMode = 'Brief';
      isLoading = true;
      queryError = null;

      if (!silent) dailyBrief = {};
    });

    try {
      final response = await AiService.fetchDailyBrief();

      AiService.asMap(response['pipeline']);
      AiService.asMap(response['revenue']);
      AiService.asList(response['today']);

      if (!mounted) return;

      setState(() {
        dailyBrief = response;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          queryError = _error(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // ==========================================
  // NEXT ACTIONS
  // ==========================================

  Future<void> _loadNextActions({bool silent = false}) async {
    if (!mounted || isLoading || _busy) return;

    setState(() {
      activeMode = 'NextActions';
      isLoading = true;
      queryError = null;

      if (!silent) apiNextActions = [];
    });

    try {
      final actions = await AiService.fetchNextActions();

      if (!mounted) return;

      setState(() {
        apiNextActions = actions;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          queryError = _error(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // ==========================================
  // PEMETAAN DRAFT ASLI
  // ==========================================

  Map<String, dynamic> _payload(Map<String, dynamic> item) {
    return _map(item['payload']);
  }

  String _productLine(Map<String, dynamic> item) {
    final line = _text(
      _payload(item)['product_line'],
      '',
    ).toLowerCase().replaceAll(RegExp(r'[\s_-]'), '');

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
        return 'Lainnya';
    }
  }

  String _reviewStatus(dynamic status) {
    switch (status?.toString().toLowerCase()) {
      case 'pending':
        return 'Menunggu';

      case 'approved':
        return 'Disetujui';

      case 'rejected':
        return 'Ditolak';

      default:
        return _text(status);
    }
  }

  String _sentStatus(dynamic value) {
    if (value == true) return 'Terkirim';
    if (value == false) return 'Belum terkirim';

    return 'Status tidak tersedia';
  }

  List<Map<String, dynamic>> get filteredDrafts {
    if (selectedSimKlinik == 'Semua') {
      return draftList;
    }

    return draftList.where((item) {
      return _productLine(item) == selectedSimKlinik;
    }).toList();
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

  Widget _button(String title, VoidCallback? onPressed) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        foregroundColor: Colors.grey.shade700,
        side: BorderSide(color: Colors.grey.shade300),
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
      ),
      child: Text(title),
    );
  }

  Widget _empty(String message) {
    return Text(
      message,
      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
    );
  }

  Widget _loading() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 20),
      child: Center(child: CircularProgressIndicator(color: primaryColor)),
    );
  }

  Widget _errorBox(String message, VoidCallback retry) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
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

  // ==========================================
  // BUILD HALAMAN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: primaryColor,
      onRefresh: loadAllBackendData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Tanya data penjualan di sini. Draft disiapkan '
            'untuk Anda salin ke WhatsApp — aplikasi tidak '
            'mengirim pesan otomatis, jadi Anda tetap '
            'yang mengirim.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),

          const SizedBox(height: 16),

          _buildTanyaDataPenjualan(),

          const SizedBox(height: 16),

          _buildDraftRekomendasi(),
        ],
      ),
    );
  }

  // ==========================================
  // CARD TANYA DATA PENJUALAN
  // ==========================================

  Widget _buildTanyaDataPenjualan() {
    return _card(
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tanya data penjualan',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),

            const SizedBox(height: 10),

            TextField(
              controller: _queryController,
              enabled: !isLoading && !_busy,
              textInputAction: TextInputAction.search,
              onSubmitted: _submitQuery,

              decoration: InputDecoration(
                hintText:
                    'Contoh: peluang mana yang paling '
                    'perlu saya kejar minggu ini?',

                hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),

                filled: true,
                fillColor: const Color(0xFFF8FAF9),

                suffixIcon: IconButton(
                  tooltip: 'Tanya',
                  onPressed: isLoading || _busy
                      ? null
                      : () => _submitQuery(_queryController.text),
                  icon: const Icon(
                    Icons.send_outlined,
                    color: primaryColor,
                    size: 20,
                  ),
                ),

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),

                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // HASIL JAWABAN AI
            if (activeMode == 'Query' && aiAnswer != null) _buildAnswer(),

            // BRIEF HARIAN
            if (activeMode == 'Brief' && dailyBrief.isNotEmpty)
              _buildBriefHarian(),

            // NEXT ACTIONS
            if (activeMode == 'NextActions' && !isLoading && queryError == null)
              _buildNextActions(),

            // ERROR API
            if (queryError != null)
              _errorBox(queryError!, () {
                if (activeMode == 'Query') {
                  _submitQuery(_queryController.text);
                } else if (activeMode == 'Brief') {
                  _loadBriefHarian();
                } else if (activeMode == 'NextActions') {
                  _loadNextActions();
                }
              }),

            if (isLoading) _loading(),

            // TOMBOL BRIEF HARIAN DAN NEXT ACTIONS
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                _button(
                  'Brief harian',
                  isLoading || _busy ? null : () => _loadBriefHarian(),
                ),

                _button(
                  'Next actions',
                  isLoading || _busy ? null : () => _loadNextActions(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // HASIL JAWABAN AI
  // ==========================================

  Widget _buildAnswer() {
    final answer = aiAnswer ?? '';
    final response = aiResponse ?? <String, dynamic>{};

    final confidence = response['confidence']?.toString().toLowerCase() ?? '';

    final rawSources = response['sources'];

    final sources = rawSources is List
        ? rawSources.whereType<Map>().toList()
        : <Map>[];

    final latencyMs = double.tryParse('${response['latency_ms'] ?? ''}');

    String confidenceLabel = confidence;
    Color confidenceColor = Colors.grey;

    switch (confidence) {
      case 'high':
        confidenceLabel = 'Tinggi';
        confidenceColor = const Color(0xFF15803D);
        break;

      case 'medium':
        confidenceLabel = 'Sedang';
        confidenceColor = const Color(0xFFB45309);
        break;

      case 'low':
        confidenceLabel = 'Rendah';
        confidenceColor = const Color(0xFFB91C1C);
        break;
    }

    if (answer.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // JUDUL HASIL
        Row(
          children: [
            const Expanded(
              child: Text(
                'Hasil',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),

            // TOMBOL SALIN JAWABAN
            IconButton(
              tooltip: 'Salin jawaban',
              icon: const Icon(Icons.copy_outlined, size: 18),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: answer));

                if (!mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Jawaban berhasil disalin.')),
                );
              },
            ),
          ],
        ),

        const SizedBox(height: 6),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAF9),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // JAWABAN AI DALAM FORMAT MARKDOWN
              MarkdownBody(
                data: answer,
                selectable: true,
                shrinkWrap: true,

                styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                    .copyWith(
                      p: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: Colors.grey.shade800,
                      ),

                      h1: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),

                      h2: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),

                      h3: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),

                      h4: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),

                      strong: const TextStyle(fontWeight: FontWeight.bold),

                      em: const TextStyle(fontStyle: FontStyle.italic),

                      code: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        color: Color(0xFF166534),
                        backgroundColor: Color(0xFFEAF2ED),
                      ),

                      blockSpacing: 12,
                      listIndent: 20,
                    ),
              ),

              // PEMBATAS METADATA
              if (confidence.isNotEmpty ||
                  sources.isNotEmpty ||
                  latencyMs != null) ...[
                const SizedBox(height: 16),
                Divider(color: Colors.grey.shade300),
                const SizedBox(height: 10),
              ],

              // TINGKAT KEYAKINAN
              if (confidence.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: confidenceColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),

                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        size: 16,
                        color: confidenceColor,
                      ),

                      const SizedBox(width: 6),

                      Flexible(
                        child: Text(
                          'Keyakinan: $confidenceLabel',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: confidenceColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),
              ],

              // SUMBER ANALISIS
              if (sources.isNotEmpty) ...[
                const Text(
                  'Sumber analisis',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),

                const SizedBox(height: 8),

                Wrap(
                  spacing: 6,
                  runSpacing: 6,

                  children: sources
                      .where(
                        (source) =>
                            source['tool'] != null &&
                            source['tool'].toString().trim().isNotEmpty,
                      )
                      .map((source) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),

                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF2ED),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFD6E5DB)),
                          ),

                          child: Text(
                            source['tool'].toString(),
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF37654C),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      })
                      .toList(),
                ),

                const SizedBox(height: 14),
              ],

              // DURASI DAN JUMLAH SUMBER
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  if (latencyMs != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_outlined,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),

                        const SizedBox(width: 5),

                        Text(
                          '${(latencyMs / 1000).toStringAsFixed(1).replaceAll('.', ',')} detik',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),

                  if (rawSources is List)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.storage_outlined,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),

                        const SizedBox(width: 5),

                        Text(
                          '${sources.length} sumber',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
      ],
    );
  }

  // ==========================================
  // TAMPILAN BRIEF HARIAN
  // ==========================================

  Widget _buildBriefHarian() {
    final pipeline = _map(dailyBrief['pipeline']);
    final revenue = _map(dailyBrief['revenue']);

    final today = dailyBrief['today'];

    final due = today is List ? _count(today.length) : '—';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _text(dailyBrief['headline']),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade800,
          ),
        ),

        const SizedBox(height: 12),

        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.15,
          children: [
            Metric(
              title: 'Deal terbuka',
              value: _count(pipeline['open_deals']),
              detail: "weighted ${_money(pipeline['weighted_pipeline'])}",
            ),

            Metric(
              title: 'MRR',
              value: _money(revenue['mrr']),
              detail: "ARR ${_money(revenue['arr'])}",
            ),

            Metric(title: 'Aktivitas', value: due, detail: 'jatuh tempo'),

            Metric(
              title: 'Perlu ditindak',
              value: _count(pipeline['stale_open_deals']),
              detail: 'lama tidak tersentuh',
            ),
          ],
        ),

        const SizedBox(height: 12),
      ],
    );
  }

  // ==========================================
  // TAMPILAN NEXT ACTIONS
  // ==========================================

  Widget _buildNextActions() {
    if (apiNextActions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _empty('Tidak ada tindakan prioritas.'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final action in apiNextActions) ...[
          _buildNextActionItem(
            title: _text(action['title']),
            subtitle: _text(action['reason']),
            badge: _text(action['priority']),
          ),

          const Divider(height: 16),
        ],

        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildNextActionItem({
    required String title,
    required String subtitle,
    required String badge,
  }) {
    final badgeColor = badge.toLowerCase() == 'high'
        ? Colors.orange
        : Colors.orange.shade700;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF252525),
                ),
              ),
            ),

            const SizedBox(width: 8),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  color: badgeColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 4),

        Text(
          subtitle,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  // ==========================================
  // CARD DRAFT DAN REKOMENDASI
  // ==========================================

  Widget _buildDraftRekomendasi() {
    final items = filteredDrafts;

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Draft & rekomendasi',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),

                // BUAT DRAFT PESAN
                IconButton(
                  onPressed: _busy ? null : _showBuatDraftPesanDialog,

                  tooltip: 'Buat Draft Pesan',

                  icon: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.grey.shade400),
                    ),
                    child: const Icon(
                      Icons.add,
                      size: 16,
                      color: Colors.black87,
                    ),
                  ),
                ),

                const SizedBox(width: 4),

                // FILTER LINI PRODUK
                DropdownButton<String>(
                  value: selectedSimKlinik,
                  underline: Container(),

                  icon: const Icon(
                    Icons.arrow_drop_down,
                    color: Colors.black87,
                  ),

                  onChanged: (value) {
                    if (value == null) return;

                    setState(() {
                      selectedSimKlinik = value;
                    });
                  },

                  items: filters.map((value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          if (draftError != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: _errorBox(
                'Gagal memuat draft: $draftError',
                () => _loadDrafts(force: true),
              ),
            ),

          if (isDraftLoading && draftList.isEmpty)
            _loading()
          else if (items.isEmpty && draftError == null)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(
                child: Text(
                  'Tidak ada draft ditemukan untuk filter ini.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else if (items.isNotEmpty)
            SizedBox(
              height: 520,
              child: ListView.separated(
                key: ValueKey(selectedSimKlinik),
                primary: false,
                padding: const EdgeInsets.all(16),

                itemCount: items.length,

                separatorBuilder: (context, index) => const Divider(height: 24),

                itemBuilder: (context, index) {
                  final item = items[index];

                  return KeyedSubtree(
                    key: ValueKey(item['id']),
                    child: _buildDraftCardItem(item),
                  );
                },
              ),
            ),

          if (_busy) const LinearProgressIndicator(color: primaryColor),
        ],
      ),
    );
  }

  // ==========================================
  // BADGE STATUS DRAFT
  // ==========================================

  Widget _statusBadge(
    String text, {
    bool success = false,
    bool rejected = false,
  }) {
    final color = success
        ? primaryColor
        : rejected
        ? Colors.red
        : Colors.orange;

    final background = success
        ? const Color(0xFFE5F4F1)
        : rejected
        ? Colors.red.shade50
        : const Color(0xFFFFF4E5);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ==========================================
  // ITEM DRAFT ASLI BACKEND
  // ==========================================

  Widget _buildDraftCardItem(Map<String, dynamic> item) {
    final payload = _payload(item);

    final status = _text(item['status'], '');

    final contactName = _text(item['contact_name'], 'Kontak belum tersedia');

    final phone = _text(item['contact_phone'], '');

    final whatsapp = _text(item['contact_whatsapp'], '');

    final email = _text(item['contact_email'], '');

    final isEmail = item['kind'] == 'draft_email';

    final contactNumber = isEmail
        ? (email.isEmpty ? 'Email belum tersedia' : email)
        : (phone.isNotEmpty
              ? 'Telp $phone'
              : whatsapp.isNotEmpty
              ? 'WA $whatsapp'
              : 'Nomor belum tersedia');

    final companyId = _id(payload['company_id']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // JUDUL DRAFT
        Text(
          _text(item['title']),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: Color(0xFF252525),
          ),
        ),

        const SizedBox(height: 6),

        // STATUS DRAFT
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _statusBadge(
              _reviewStatus(status),
              success: status == 'approved',
              rejected: status == 'rejected',
            ),

            _statusBadge(
              _sentStatus(item['sent']),
              success: item['sent'] == true,
            ),

            _button(
              'Pilih aksi',
              _busy ? null : () => _showPilihAksiDialog(item),
            ),
          ],
        ),

        const SizedBox(height: 8),

        // INFORMASI KONTAK
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '$contactName - ',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),

            Text(
              '$contactNumber ',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),

            InkWell(
              onTap: _busy || companyId == null
                  ? null
                  : () => _showUbahNomorDialog(item),

              child: Text(
                'Ubah nomor',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: companyId == null ? Colors.grey : primaryColor,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // ISI PESAN DARI FIELD BODY
        _DraftMessage(
          message: _text(item['body'], 'Isi pesan belum tersedia.'),
        ),

        const SizedBox(height: 8),

        // REKOMENDASI TINDAK LANJUT
        if (_text(payload['next_step'], '').isNotEmpty)
          Text(
            _text(payload['next_step']),
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
      ],
    );
  }

  // ==========================================
  // SIMPAN PERUBAHAN KE SERVER
  // ==========================================

  Future<void> _mutate(
    Future<dynamic> Function() action,
    String successMessage,
  ) async {
    if (!mounted || _busy) return;

    setState(() => _busy = true);

    try {
      await action();

      if (!mounted) return;

      _notify(successMessage);

      // Ambil ulang daftar dari server.
      // Tidak mengubah status secara lokal.
      await _loadDrafts(force: true);
    } catch (error) {
      _notify('Gagal menyimpan: ${_error(error)}');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ==========================================
  // MODAL BUAT DRAFT PESAN
  // ==========================================

  Future<void> _showBuatDraftPesanDialog() async {
    if (_busy) return;

    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const _BuatDraftDialog(),
    );

    if (data == null || !mounted) return;

    await _mutate(
      () => AiService.createDraft(
        kind: data['kind'].toString(),
        companyId: data['company_id'],
        dealId: data['deal_id'],
        goal: data['goal'].toString(),
      ),
      'Draft pesan berhasil dibuat dan tersimpan!',
    );
  }

  // ==========================================
  // MODAL PILIH AKSI
  // ==========================================

  Future<void> _showPilihAksiDialog(Map<String, dynamic> item) async {
    final recommendationId = _id(item['id']);

    final action = await showDialog<String>(
      context: context,

      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),

        contentPadding: const EdgeInsets.symmetric(vertical: 8),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),

        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              dense: true,

              title: const Text(
                'Salin',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              trailing: Icon(Icons.copy, size: 16, color: Colors.grey.shade400),

              onTap: () => Navigator.pop(ctx, 'copy'),
            ),

            const Divider(height: 1),

            ListTile(
              dense: true,
              enabled: recommendationId != null,

              title: const Text(
                'Setujui',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              trailing: const Icon(
                Icons.check_circle_outline,
                size: 16,
                color: primaryColor,
              ),

              onTap: () => Navigator.pop(ctx, 'approved'),
            ),

            const Divider(height: 1),

            ListTile(
              dense: true,
              enabled: recommendationId != null,

              title: const Text(
                'Tolak',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              trailing: const Icon(
                Icons.cancel_outlined,
                size: 16,
                color: Colors.red,
              ),

              onTap: () => Navigator.pop(ctx, 'rejected'),
            ),

            const Divider(height: 1),

            ListTile(
              dense: true,

              enabled: recommendationId != null && item['sent'] != true,

              title: const Text(
                'Tandai terkirim',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              trailing: const Icon(
                Icons.send_outlined,
                size: 16,
                color: Colors.blue,
              ),

              onTap: () => Navigator.pop(ctx, 'sent'),
            ),
          ],
        ),
      ),
    );

    if (action == null || !mounted) return;

    // SALIN PESAN
    if (action == 'copy') {
      final body = _text(item['body'], '');

      if (body.isEmpty) {
        _notify('Isi pesan belum tersedia.');
        return;
      }

      await Clipboard.setData(ClipboardData(text: body));

      _notify('Draft berhasil disalin ke clipboard!');

      return;
    }

    if (recommendationId == null) {
      _notify('ID rekomendasi tidak tersedia.');
      return;
    }

    // SETUJUI DRAFT
    if (action == 'approved') {
      await _mutate(
        () => AiService.reviewRecommendation(
          recommendationId: recommendationId,
          status: 'approved',
        ),
        'Draft berhasil disetujui.',
      );
    }

    // TOLAK DRAFT
    if (action == 'rejected') {
      final confirmed = await _confirm(
        'Tolak draft?',
        'Status draft akan diperbarui di backend.',
      );

      if (!confirmed || !mounted) return;

      await _mutate(
        () => AiService.reviewRecommendation(
          recommendationId: recommendationId,
          status: 'rejected',
        ),
        'Draft berhasil ditolak.',
      );
    }

    // TANDAI TERKIRIM
    if (action == 'sent') {
      final confirmed = await _confirm(
        'Tandai terkirim?',
        'Pastikan pesan sudah benar-benar dikirim '
            'secara manual. Tombol ini hanya mengubah '
            'status dan tidak mengirim pesan WhatsApp.',
      );

      if (!confirmed || !mounted) return;

      await _mutate(
        () => AiService.markRecommendationSent(
          recommendationId: recommendationId,
          sent: true,
        ),
        'Draft berhasil ditandai terkirim.',
      );
    }
  }

  // ==========================================
  // KONFIRMASI
  // ==========================================

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),

              _primaryButton('Lanjut', () => Navigator.pop(ctx, true)),
            ],
          ),
        ) ??
        false;
  }

  // ==========================================
  // MODAL UBAH NOMOR KONTAK
  // ==========================================

  Future<void> _showUbahNomorDialog(Map<String, dynamic> item) async {
    if (_busy) return;

    final companyId = _id(_payload(item)['company_id']);

    final contactId = _id(item['contact_id']);

    if (companyId == null) {
      _notify('ID perusahaan tidak tersedia.');
      return;
    }

    final values = await showDialog<Map<String, String>>(
      context: context,

      builder: (ctx) => _UbahNomorDialog(
        initialName: _text(item['contact_name'], ''),
        initialPhone: _text(item['contact_phone'], ''),
        initialWhatsapp: _text(item['contact_whatsapp'], ''),
      ),
    );

    if (values == null || !mounted) return;

    await _mutate(
      () => AiService.updateCompanyContact(
        companyId: companyId,
        contactId: contactId,
        name: values['name'] ?? '',
        phone: values['phone'] ?? '',
        whatsapp: values['whatsapp'] ?? '',
      ),
      'Nomor kontak perusahaan berhasil diperbarui!',
    );
  }
}

// ==========================================
// WIDGET SCROLL PESAN DRAFT
// ==========================================

class _DraftMessage extends StatefulWidget {
  final String message;

  const _DraftMessage({required this.message});

  @override
  State<_DraftMessage> createState() => _DraftMessageState();
}

class _DraftMessageState extends State<_DraftMessage> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 140,

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: const Color(0xFFF8FAF9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),

      child: Scrollbar(
        controller: _controller,
        thumbVisibility: true,

        child: SingleChildScrollView(
          controller: _controller,
          primary: false,

          child: SelectableText(
            widget.message,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: Colors.grey.shade800,
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// DIALOG BUAT DRAFT PESAN
// ==========================================

class _BuatDraftDialog extends StatefulWidget {
  const _BuatDraftDialog();

  @override
  State<_BuatDraftDialog> createState() => _BuatDraftDialogState();
}

class _BuatDraftDialogState extends State<_BuatDraftDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _goalController = TextEditingController(
    text:
        'Sapa hangat dan tanyakan kebutuhan operasional; '
        'jangan menawarkan demo pada pesan pertama. '
        'Tawarkan sesi interaktif Pilar Assist '
        'setelah prospek merespons.',
  );

  String selectedKind = 'draft_whatsapp';

  int? selectedCompanyId;
  int? selectedDealId;

  late Future<List<Map<String, dynamic>>> _companies;
  late Future<List<Map<String, dynamic>>> _deals;

  @override
  void initState() {
    super.initState();

    _companies = AiService.fetchCompanies();
    _deals = AiService.fetchDeals();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _goalController.dispose();

    super.dispose();
  }

  void _searchCompanies() {
    FocusScope.of(context).unfocus();

    setState(() {
      selectedCompanyId = null;
      selectedDealId = null;

      _companies = AiService.fetchCompanies(query: _searchController.text);

      _deals = AiService.fetchDeals();
    });
  }

  void _changeCompany(int? value) {
    setState(() {
      selectedCompanyId = value == 0 ? null : value;

      selectedDealId = null;

      _deals = AiService.fetchDeals(companyId: selectedCompanyId);
    });
  }

  Widget _errorWidget(Object error, VoidCallback retry) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _error(error),
          style: const TextStyle(color: Colors.red, fontSize: 12),
        ),

        TextButton(onPressed: retry, child: const Text('Coba lagi')),
      ],
    );
  }

  Map<int, Map<String, dynamic>> _uniqueItems(
    List<Map<String, dynamic>> items,
  ) {
    final result = <int, Map<String, dynamic>>{};

    for (final item in items) {
      final id = _id(item['id']);

      if (id != null && id > 0) {
        result[id] = item;
      }
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),

      contentPadding: const EdgeInsets.all(14),

      title: const Text(
        'BUAT DRAFT PESAN',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Color(0xFF335C53),
        ),
      ),

      content: SizedBox(
        width: MediaQuery.of(context).size.width,

        child: SingleChildScrollView(
          child: Form(
            key: _formKey,

            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // JENIS DRAFT
                DropdownButtonFormField<String>(
                  initialValue: selectedKind,
                  isExpanded: true,
                  decoration: _inputDecoration('Jenis'),

                  items: const [
                    DropdownMenuItem(
                      value: 'draft_whatsapp',
                      child: Text('WhatsApp'),
                    ),

                    DropdownMenuItem(
                      value: 'draft_email',
                      child: Text('Email'),
                    ),
                  ],

                  onChanged: (value) {
                    if (value != null) {
                      selectedKind = value;
                    }
                  },
                ),

                const SizedBox(height: 12),

                // PENCARIAN PERUSAHAAN BACKEND
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,

                  onSubmitted: (_) => _searchCompanies(),

                  decoration: _inputDecoration('Cari perusahaan').copyWith(
                    suffixIcon: IconButton(
                      onPressed: _searchCompanies,
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // DROPDOWN PERUSAHAAN
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _companies,

                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const LinearProgressIndicator();
                    }

                    if (snapshot.hasError) {
                      return _errorWidget(snapshot.error!, _searchCompanies);
                    }

                    final companies = _uniqueItems(snapshot.data ?? []);

                    return DropdownButtonFormField<int>(
                      key: ObjectKey(_companies),

                      initialValue: companies.containsKey(selectedCompanyId)
                          ? selectedCompanyId
                          : 0,

                      isExpanded: true,

                      decoration: _inputDecoration('Perusahaan'),

                      items: [
                        const DropdownMenuItem(value: 0, child: Text('—')),

                        ...companies.entries.map((entry) {
                          return DropdownMenuItem<int>(
                            value: entry.key,
                            child: Text(
                              _text(entry.value['name']),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }),
                      ],

                      onChanged: _changeCompany,
                    );
                  },
                ),

                const SizedBox(height: 4),

                const Text(
                  'Maksimal 30 hasil pencarian perusahaan.',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),

                const SizedBox(height: 12),

                // DROPDOWN DEAL
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _deals,

                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const LinearProgressIndicator();
                    }

                    if (snapshot.hasError) {
                      return _errorWidget(snapshot.error!, () {
                        setState(() {
                          _deals = AiService.fetchDeals(
                            companyId: selectedCompanyId,
                          );
                        });
                      });
                    }

                    final deals = _uniqueItems(snapshot.data ?? []);

                    return DropdownButtonFormField<int>(
                      key: ObjectKey(_deals),

                      initialValue: deals.containsKey(selectedDealId)
                          ? selectedDealId
                          : 0,

                      isExpanded: true,

                      decoration: _inputDecoration('Deal'),

                      items: [
                        const DropdownMenuItem(value: 0, child: Text('—')),

                        ...deals.entries.map((entry) {
                          final deal = entry.value;

                          return DropdownMenuItem<int>(
                            value: entry.key,
                            child: Text(
                              _text(deal['name'], _text(deal['company'])),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }),
                      ],

                      onChanged: (value) {
                        selectedDealId = value == 0 ? null : value;
                      },
                    );
                  },
                ),

                const SizedBox(height: 4),

                const Text(
                  'Maksimal 50 deal. Pilih perusahaan '
                  'untuk mempersempit daftar.',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),

                const SizedBox(height: 12),

                // TUJUAN DRAFT
                TextFormField(
                  controller: _goalController,
                  maxLines: 4,

                  decoration: _inputDecoration('Tujuan'),

                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Tujuan wajib diisi.';
                    }

                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),

      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),

          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.grey.shade700,
          ),

          child: const Text('Batal'),
        ),

        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
          ),

          onPressed: () {
            if (!_formKey.currentState!.validate()) {
              return;
            }

            if (selectedCompanyId == null && selectedDealId == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Pilih perusahaan atau deal terlebih dahulu.'),
                ),
              );

              return;
            }

            Navigator.pop(context, <String, dynamic>{
              'kind': selectedKind,
              'company_id': ?selectedCompanyId,
              'deal_id': ?selectedDealId,
              'goal': _goalController.text.trim(),
            });
          },

          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

// ==========================================
// DIALOG UBAH NOMOR KONTAK
// ==========================================

class _UbahNomorDialog extends StatefulWidget {
  final String initialName;
  final String initialPhone;
  final String initialWhatsapp;

  const _UbahNomorDialog({
    required this.initialName,
    required this.initialPhone,
    required this.initialWhatsapp,
  });

  @override
  State<_UbahNomorDialog> createState() => _UbahNomorDialogState();
}

class _UbahNomorDialogState extends State<_UbahNomorDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _whatsappController;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.initialName);

    _phoneController = TextEditingController(text: widget.initialPhone);

    _whatsappController = TextEditingController(text: widget.initialWhatsapp);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _whatsappController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),

      contentPadding: const EdgeInsets.all(16),

      title: const Text(
        'NOMOR KONTAK PERUSAHAAN',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Color(0xFF335C53),
        ),
      ),

      content: SizedBox(
        width: MediaQuery.of(context).size.width,

        child: SingleChildScrollView(
          child: Form(
            key: _formKey,

            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameController,

                  decoration: _inputDecoration('Nama kontak')
                      .copyWith(helperText: 'Opsional'),
                ),

                const SizedBox(height: 12),

                TextFormField(
                  controller: _phoneController,

                  keyboardType: TextInputType.phone,

                  decoration: _inputDecoration('Nomor telepon'),

                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Nomor telepon wajib diisi.';
                    }

                    if (!RegExp(r'\d').hasMatch(value!)) {
                      return 'Nomor telepon tidak valid.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                TextFormField(
                  controller: _whatsappController,

                  keyboardType: TextInputType.phone,

                  decoration: _inputDecoration('Nomor WhatsApp')
                      .copyWith(helperText: 'Opsional'),

                  validator: (value) {
                    final text = value?.trim() ?? '';

                    if (text.isNotEmpty && !RegExp(r'\d').hasMatch(text)) {
                      return 'Nomor WhatsApp tidak valid.';
                    }

                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),

      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),

          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.grey.shade700,
          ),

          child: const Text('Batal'),
        ),

        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
          ),

          onPressed: () {
            if (!_formKey.currentState!.validate()) {
              return;
            }

            Navigator.pop(context, <String, String>{
              'name': _nameController.text.trim(),
              'phone': _phoneController.text.trim(),
              'whatsapp': _whatsappController.text.trim(),
            });
          },

          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
