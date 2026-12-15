import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/home_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

class HariIniPage extends StatefulWidget {
  final Function(String menu)? onNavigateMenu;
  final Function(int bottomNavIndex)? onNavigateBottomNav;

  const HariIniPage({super.key, this.onNavigateMenu, this.onNavigateBottomNav});

  @override
  State<HariIniPage> createState() => _HariIniPageState();
}

class _HariIniPageState extends State<HariIniPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // ==========================================
  // STATE HALAMAN
  // ==========================================

  late TabController _tabController;

  Timer? _timer;

  bool isLoading = true;
  bool _fetching = false;
  bool _busy = false;
  bool _detailLoading = false;

  String? errorMessage;
  String? detailError;
  String? catalogError;

  Map<String, dynamic> _home = {};
  Map<String, dynamic> _leadCounts = {};
  Map<String, dynamic> _deal = {};

  List<Map<String, dynamic>> _info = [];
  List<Map<String, dynamic>> _stages = [];
  List<Map<String, dynamic>> _users = [];

  int? selectedDealId;
  int? selectedStageId;

  int _detailRequest = 0;

  static const _topics = {
    'kontak': 'Kontak',
    'alamat': 'Alamat',
    'jam_kerja': 'Jam kerja',
    'umum': 'Informasi umum',
  };

  // ==========================================
  // INISIALISASI DAN REFRESH OTOMATIS
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _tabController = TabController(length: 2, vsync: this);

    loadHomeData();

    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted &&
          TickerMode.valuesOf(context).enabled &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          selectedDealId == null &&
          !_busy) {
        loadHomeData();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        selectedDealId == null) {
      loadHomeData();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    _tabController.dispose();

    super.dispose();
  }

  // ==========================================
  // HELPER DATA JSON
  // ==========================================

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
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  String _text(dynamic value, [String fallback = '—']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  int? _id(dynamic value) {
    return int.tryParse(value?.toString() ?? '');
  }

  String _count(dynamic value) {
    if (value is! num) return '—';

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

    final parts = number
        .toStringAsFixed(number == number.roundToDouble() ? 0 : 2)
        .split('.');

    final whole = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    return 'Rp $whole'
        '${parts.length > 1 ? ',${parts[1]}' : ''}';
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(_text(value, ''));

    if (date == null) return _text(value);

    final wib = date.toUtc().add(const Duration(hours: 7));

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

    return '${wib.day} ${months[wib.month - 1]}, '
        '${wib.hour.toString().padLeft(2, '0')}.'
        '${wib.minute.toString().padLeft(2, '0')}';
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
  // PEMETAAN DATA MOBILE HOME
  // ==========================================

  Map<String, dynamic> get _counts => _map(_home['counts']);

  Map<String, dynamic> get _brief => _map(_home['brief']);

  String get handledAi => _count(_counts['chats_ai']);

  String get waitingAgent => _count(_counts['chats_cs']);

  String get newProspects => _count(_leadCounts['new']);

  String get contacted => _count(_leadCounts['contacted']);

  String get dueCount => _count(_counts['due']);

  String get staleCount => _count(_counts['stale']);

  String get draftCount => _count(_counts['drafts']);

  String get digest => _text(_home['digest'], '');

  List<Map<String, dynamic>> get staleDealsList => _list(_brief['stale']);

  List<Map<String, dynamic>> get dueActivities => _list(_brief['today']);

  List<Map<String, dynamic>> get drafts => _list(_home['drafts']);

  List<Map<String, dynamic>> get chats => _list(_home['chats']);

  List<Map<String, dynamic>> get dealActivities => _list(_deal['activities']);

  List<Map<String, dynamic>> get lineItems => _list(_deal['line_items']);

  bool _filled(String topic) {
    return _info.any(
      (item) => item['topic'] == topic && _text(item['content'], '').isNotEmpty,
    );
  }

  String get infoCompany {
    final filledCount = _topics.keys.where(_filled).length;

    return '$filledCount/${_topics.length}';
  }

  // ==========================================
  // INFORMASI CHAT
  // ==========================================

  String _chatName(Map<String, dynamic> chat) {
    final name = _text(chat['patient_name'], '');
    final phone = _text(chat['wa_contact'], '');

    if (name.isNotEmpty) return name;

    if (phone.isEmpty) return '—';

    return phone.startsWith('+') ? phone : '+$phone';
  }

  String _avatar(String name) {
    final clean = name.replaceFirst('+', '').trim();

    return clean.isEmpty ? '?' : clean.substring(0, 1).toUpperCase();
  }

  String _chatStatus(dynamic mode) {
    switch (mode?.toString().toUpperCase()) {
      case 'AI':
        return 'AI';

      case 'HUMAN':
        return 'Petugas';

      case 'CLOSED':
        return 'Selesai';

      default:
        return _text(mode);
    }
  }

  // ==========================================
  // INFORMASI DEAL
  // ==========================================

  String _dealStatus(dynamic status) {
    switch (status) {
      case 'open':
        return 'Terbuka';

      case 'won':
        return 'Berhasil';

      case 'lost':
        return 'Kalah';

      default:
        return _text(status);
    }
  }

  String get _ownerName {
    final ownerId = _id(_deal['owner_user_id']);

    if (ownerId == null) return '—';

    for (final user in _users) {
      if (_id(user['id']) == ownerId) {
        return _text(user['name'], 'ID $ownerId');
      }
    }

    return 'ID $ownerId';
  }

  String _stageLabel(Map<String, dynamic> stage) {
    return '${_text(stage['name'])}'
        '${stage['probability'] == null ? '' : ' (${stage['probability']}%)'}';
  }

  String _interval(dynamic value) {
    switch (value) {
      case 'one_time':
        return 'Sekali';

      case 'monthly':
        return 'Bulanan';

      case 'annual':
      case 'yearly':
        return 'Tahunan';

      default:
        return _text(value);
    }
  }

  // ==========================================
  // AMBIL DATA BACKEND
  // ==========================================

  Future<void> loadHomeData() async {
    if (!mounted || _fetching) return;

    _fetching = true;

    if (_home.isEmpty) {
      setState(() => isLoading = true);
    }

    try {
      final result = await Future.wait<Object>([
        HomeService.fetchMobileHome(),
        HomeService.fetchCompanyInfo(),
        HomeService.fetchLeadCounts(),
      ]);

      final home = result[0] as Map<String, dynamic>;

      final counts = HomeService.object(home['counts'], 'counts');

      final brief = HomeService.object(home['brief'], 'brief');

      for (final key in ['chats_ai', 'chats_cs', 'due', 'stale', 'drafts']) {
        if (counts[key] is! num) {
          throw FormatException('Field counts.$key tidak sesuai.');
        }
      }

      HomeService.records(brief['today'], 'Aktivitas jatuh tempo');

      HomeService.records(brief['stale'], 'Deal stale');

      HomeService.records(home['drafts'], 'Draft');

      HomeService.records(home['chats'], 'Chat');

      final leadCounts = result[2] as Map<String, dynamic>;

      if (leadCounts['new'] is! num || leadCounts['contacted'] is! num) {
        throw const FormatException('Jumlah prospek tidak tersedia.');
      }

      if (!mounted) return;

      setState(() {
        _home = home;

        _info = result[1] as List<Map<String, dynamic>>;

        _leadCounts = leadCounts;

        errorMessage = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          errorMessage = _error(error);
        });
      }
    } finally {
      _fetching = false;

      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // ==========================================
  // BUKA DETAIL DEAL BERDASARKAN ID
  // ==========================================

  Future<void> _openDeal(int id) async {
    if (!mounted) return;

    final request = ++_detailRequest;

    setState(() {
      selectedDealId = id;
      _detailLoading = true;

      detailError = null;
      catalogError = null;

      _deal = {};
      _stages = [];
      _users = [];

      selectedStageId = null;
    });

    try {
      final data = await HomeService.fetchDeal(id);

      if (!mounted || request != _detailRequest) {
        return;
      }

      setState(() {
        _deal = data;
        selectedStageId = _id(data['stage_id']);
      });

      // Ambil tahapan pipeline dari server.
      try {
        final pipelines = await HomeService.fetchPipelines();

        final stageList = <Map<String, dynamic>>[];

        for (final pipeline in pipelines) {
          if (_id(pipeline['id']) == _id(data['pipeline_id'])) {
            stageList.addAll(
              _list(pipeline['stages'])
                  .where((stage) => _id(stage['id']) != null),
            );
          }
        }

        final unique = <int, Map<String, dynamic>>{};

        for (final stage in stageList) {
          unique[_id(stage['id'])!] = stage;
        }

        if (!mounted || request != _detailRequest) {
          return;
        }

        setState(() {
          _stages = unique.values.toList();

          if (!_stages.any((stage) => _id(stage['id']) == selectedStageId)) {
            selectedStageId = null;
          }

          if (_stages.isEmpty) {
            catalogError = 'Daftar tahap pipeline tidak tersedia.';
          }
        });
      } catch (error) {
        if (mounted && request == _detailRequest) {
          setState(() {
            catalogError = _error(error);
          });
        }
      }

      // Ambil nama sales owner.
      try {
        final users = await HomeService.fetchUsers();

        if (mounted && request == _detailRequest) {
          setState(() => _users = users);
        }
      } catch (_) {
        // Jika gagal, owner ditampilkan berdasarkan ID.
      }
    } catch (error) {
      if (mounted && request == _detailRequest) {
        setState(() {
          detailError = _error(error);
        });
      }
    } finally {
      if (mounted && request == _detailRequest) {
        setState(() => _detailLoading = false);
      }
    }
  }

  void _closeDeal() {
    ++_detailRequest;

    setState(() {
      selectedDealId = null;
      _detailLoading = false;
      _deal = {};
    });

    loadHomeData();
  }

  // ==========================================
  // SIMPAN PERUBAHAN KE BACKEND
  // ==========================================

  Future<void> _mutate(Future<void> Function() action, String message) async {
    if (!mounted || _busy) return;

    final dealId = selectedDealId;

    setState(() => _busy = true);

    try {
      await action();

      if (!mounted) return;

      _notify(message);

      while (_fetching && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      if (!mounted) return;

      await loadHomeData();

      if (dealId != null && selectedDealId == dealId) {
        await _openDeal(dealId);
      }
    } catch (error) {
      _notify(_error(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ==========================================
  // SALIN RINGKASAN
  // ==========================================

  Future<void> _copyRingkasan() async {
    if (digest.isEmpty) {
      _notify('Ringkasan belum tersedia.');
      return;
    }

    await Clipboard.setData(ClipboardData(text: digest));

    _notify('Ringkasan fokus hari ini berhasil disalin ke clipboard!');
  }

  // ==========================================
  // BAGIKAN KE WHATSAPP
  // ==========================================

  Future<void> _shareToWhatsApp() async {
    if (digest.isEmpty) {
      _notify('Ringkasan belum tersedia.');
      return;
    }

    try {
      final url = Uri.https('wa.me', '/', {'text': digest});

      final launched = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        _notify('Tidak dapat membuka WhatsApp.');
      }
    } catch (_) {
      _notify('Tidak dapat membuka WhatsApp.');
    }
  }

  // ==========================================
  // HELPER TAMPILAN
  // ==========================================

  Widget _empty(String message) {
    return Text(
      message,
      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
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

  Widget _button(
    String title,
    VoidCallback? onPressed, {
    double fontSize = 11,
    Color? color,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        foregroundColor: color ?? Colors.grey.shade700,
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Text(title, style: TextStyle(fontSize: fontSize)),
    );
  }

  Widget _primaryButton(String title, VoidCallback? onPressed) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        visualDensity: VisualDensity.compact,
      ),
      child: Text(title, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _badge(String value, {bool orange = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: orange ? const Color(0xFFFFF4E5) : const Color(0xFFE5F4F1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        value,
        style: TextStyle(
          color: orange ? Colors.orange : primaryColor,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _metricGrid(List<Widget> children) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.15,
      children: children,
    );
  }

  Widget _sectionHeader(String title, {Widget? action, double fontSize = 15}) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize),
            ),
          ),

          ?action,
        ],
      ),
    );
  }

  Widget _focusSection({
    required String title,
    required String count,
    required String buttonTitle,
    required VoidCallback onPressed,
    required List<Widget> children,
    bool orange = false,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),

              const SizedBox(width: 5),

              _badge(count, orange: orange),

              const SizedBox(width: 8),

              _button(buttonTitle, onPressed),
            ],
          ),

          const SizedBox(height: 8),

          ...children,
        ],
      ),
    );
  }

  Widget _refresh(Widget child) {
    return RefreshIndicator(
      onRefresh: loadHomeData,
      color: primaryColor,
      child: child,
    );
  }

  // ==========================================
  // TAMPILAN UTAMA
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
              Tab(text: 'Ringkasan'),
              Tab(text: 'Tindak lanjut'),
            ],
          ),
        ),

        if (errorMessage != null && _home.isNotEmpty)
          MaterialBanner(
            content: Text('Gagal memperbarui: $errorMessage'),
            actions: [
              TextButton(
                onPressed: loadHomeData,
                child: const Text('Coba lagi'),
              ),
            ],
          ),

        Expanded(
          child: isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: primaryColor),
                )
              : _home.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(errorMessage ?? 'Data belum tersedia.'),

                      TextButton(
                        onPressed: loadHomeData,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _refresh(_buildRingkasanTab()),

                    selectedDealId == null
                        ? _refresh(_buildTindakLanjutTab())
                        : _buildTindakLanjutTab(),
                  ],
                ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB RINGKASAN
  // ==========================================

  Widget _buildRingkasanTab() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        _metricGrid([
          Metric(
            title: 'Ditangani AI',
            value: handledAi,
            detail: 'Percakapan aktif',
          ),

          Metric(
            title: 'Menunggu petugas',
            value: waitingAgent,
            detail: 'Perlu dibalas di inbox',
          ),

          Metric(
            title: 'Info perusahaan',
            value: infoCompany,
            detail: 'Topik terisi',
          ),

          Metric(
            title: 'Prospek baru',
            value: newProspects,
            detail: '$contacted Sudah dihubungi',
          ),
        ]),

        const SizedBox(height: 16),

        // FOKUS HARI INI
        _buildFokusHariIni(),

        const SizedBox(height: 16),

        // PERCAKAPAN TERBARU
        _buildPercakapanTerbaru(),

        const SizedBox(height: 16),

        // INFO PERUSAHAAN
        _buildInfoPerusahaan(),
      ],
    );
  }

  // ==========================================
  // FOKUS HARI INI
  // ==========================================

  Widget _buildFokusHariIni() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fokus hari ini',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _copyRingkasan,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          foregroundColor: Colors.grey.shade700,
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                        child: const Text(
                          'Salin ringkasan',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: OutlinedButton(
                        onPressed: _shareToWhatsApp,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          foregroundColor: Colors.grey.shade700,
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                        child: const Text(
                          'Bagikan ke WhatsApp',
                          style: TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // AKTIVITAS JATUH TEMPO
          _focusSection(
            title: 'Aktivitas jatuh tempo',
            count: dueCount,
            buttonTitle: 'Buka tugas',
            onPressed: () {
              _tabController.animateTo(1);
            },
            children: [
              if (dueActivities.isEmpty)
                _empty('Tidak ada aktivitas dalam ringkasan.'),

              ...dueActivities.map((activity) => _activityTile(activity)),
            ],
          ),

          const Divider(height: 1),

          // PELUANG PERLU DITINDAK
          _focusSection(
            title: 'Peluang perlu ditindak',
            count: staleCount,
            buttonTitle: 'Buka peluang',
            orange: true,
            onPressed: () {
              widget.onNavigateMenu?.call('Peluang');
            },
            children: [
              if (staleDealsList.isEmpty) _empty('Tidak ada.'),

              for (final deal in staleDealsList)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _text(deal['name']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),

                      const SizedBox(width: 8),

                      Text(
                        _money(deal['value']),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const Divider(height: 1),

          // PESAN SIAP DIKIRIM
          _focusSection(
            title: 'Pesan siap dikirim',
            count: draftCount,
            buttonTitle: 'Buka Asisten AI',
            orange: true,
            onPressed: () {
              widget.onNavigateMenu?.call('Tanya Asisten AI');
            },
            children: [
              if (drafts.isEmpty) _empty('Tidak ada draft dalam ringkasan.'),

              for (final draft in drafts) ...[
                _buildRowItem(
                  _text(draft['title']),
                  'Pesan siap disalin ke WhatsApp',
                ),

                const SizedBox(height: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRowItem(String title, String trailing) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),

        const SizedBox(width: 8),

        Text(
          trailing,
          style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
        ),
      ],
    );
  }

  // ==========================================
  // PERCAKAPAN TERBARU DARI BACKEND
  // ==========================================

  Widget _buildPercakapanTerbaru() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Percakapan terbaru',
            action: TextButton(
              onPressed: () {
                widget.onNavigateBottomNav?.call(0);
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.grey.shade700,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Lihat Semua', style: TextStyle(fontSize: 12)),
            ),
          ),

          const Divider(height: 1),

          SizedBox(
            height: 240,
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                if (chats.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: _empty('Belum ada percakapan.'),
                  ),

                for (final chat in chats) ...[
                  _buildChatListTile(
                    _avatar(_chatName(chat)),
                    _chatName(chat),
                    _text(chat['last_message']),
                    _date(chat['last_inbound_at'] ?? chat['opened_at']),
                    _chatStatus(chat['mode']),
                  ),

                  const Divider(height: 1),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatListTile(
    String avatar,
    String title,
    String subtitle,
    String time,
    String status,
  ) {
    return ListTile(
      dense: true,
      onTap: () {
        widget.onNavigateBottomNav?.call(0);
      },

      leading: CircleAvatar(
        backgroundColor: const Color(0xFFE5F4F1),
        child: Text(
          avatar,
          style: const TextStyle(
            color: primaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      title: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          const SizedBox(width: 4),

          Text(
            time,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
          ),
        ],
      ),

      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),

      trailing: Text(
        status,
        style: TextStyle(color: Colors.grey.shade700, fontSize: 11),
      ),
    );
  }

  // ==========================================
  // INFO PERUSAHAAN
  // ==========================================

  Widget _buildInfoPerusahaan() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Info perusahaan',
            action: _button('Kelola Info', () {
              widget.onNavigateMenu?.call('Info perusahaan');
            }, fontSize: 12),
          ),

          const Divider(height: 1),

          for (final topic in _topics.entries) ...[
            _buildInfoCompanyTile(topic.value, _filled(topic.key)),

            if (topic.key != _topics.keys.last) const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoCompanyTile(String title, bool filled) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: filled ? const Color(0xFFE5F4F1) : const Color(0xFFFFF4E5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              filled ? 'Terisi' : 'Belum terisi',
              style: TextStyle(
                color: filled ? primaryColor : Colors.orange,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(width: 8),

          _button('Ubah', () {
            widget.onNavigateMenu?.call('Info perusahaan');
          }),
        ],
      ),
    );
  }

  // ==========================================
  // TAB TINDAK LANJUT
  // ==========================================

  Widget _buildTindakLanjutTab() {
    if (selectedDealId != null) {
      return _buildDetailDealStaleView();
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Follow-up yang perlu dikerjakan hari ini '
          'dan deal yang belum bergerak. '
          'Tandai aktivitas selesai setelah dihubungi.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),

        const SizedBox(height: 16),

        _metricGrid([
          Metric(
            title: 'Aktivitas jatuh tempo',
            value: dueCount,
            detail: 'perlu ditindaklanjuti',
          ),

          Metric(
            title: 'Deal stale',
            value: staleCount,
            detail: 'tanpa update 14 hari',
          ),
        ]),

        const SizedBox(height: 16),

        // AKTIVITAS JATUH TEMPO
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader('Aktivitas jatuh tempo', fontSize: 14),

              const Divider(height: 1),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dueActivities.isEmpty)
                      _empty(
                        'Tidak ada tindak lanjut '
                        'dalam ringkasan.',
                      ),

                    ...dueActivities.map(
                      (activity) => _activityTile(activity, complete: true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // DEAL STALE
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader('Deal stale', fontSize: 14),

              const Divider(height: 1),

              if (staleDealsList.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: _empty('Tidak ada.'),
                ),

              for (final deal in staleDealsList) ...[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),

                  title: Text(
                    _text(deal['name']),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),

                  subtitle: Text(
                    _money(deal['value']),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),

                  trailing: _button(
                    'Buka',
                    _id(deal['id']) == null
                        ? null
                        : () => _openDeal(_id(deal['id'])!),
                    fontSize: 12,
                  ),
                ),

                const Divider(height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // AKTIVITAS
  // ==========================================

  Widget _activityTile(Map<String, dynamic> item, {bool complete = false}) {
    final id = _id(item['id']);

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,

      title: Text(_text(item['body'] ?? item['title'] ?? item['kind'])),

      subtitle: Text('Jatuh tempo: ${_date(item['due_at'])}'),

      trailing: complete && id != null
          ? _button('Selesai', _busy ? null : () => _complete(id))
          : null,
    );
  }

  Future<void> _complete(int id) async {
    final confirmed = await _confirm(
      'Tandai aktivitas selesai?',
      'Aktivitas akan diperbarui di server.',
    );

    if (!confirmed || !mounted) return;

    await _mutate(
      () => HomeService.completeActivity(id, 'Sudah dihubungi'),
      'Aktivitas selesai.',
    );
  }

  // ==========================================
  // DETAIL DEAL STALE
  // ==========================================

  Widget _buildDetailDealStaleView() {
    if (_detailLoading) {
      return const Center(
        child: CircularProgressIndicator(color: primaryColor),
      );
    }

    if (detailError != null || _deal.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(detailError ?? 'Detail tidak tersedia.'),

            TextButton(
              onPressed: () {
                if (selectedDealId != null) {
                  _openDeal(selectedDealId!);
                }
              },
              child: const Text('Coba lagi'),
            ),

            TextButton(
              onPressed: _closeDeal,
              child: const Text('Kembali ke deal'),
            ),
          ],
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Ringkasan deal: nilai, chat terakhir, '
          'draft, dan aktivitas.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),

        const SizedBox(height: 12),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _button('Kembali ke deal', _busy ? null : _closeDeal, fontSize: 12),

            _button('Ambil deal', _busy ? null : _assignDeal, fontSize: 12),

            _button('Ubah deal', _busy ? null : _editDeal, fontSize: 12),
          ],
        ),

        const SizedBox(height: 16),

        // METRIK DETAIL DEAL
        _metricGrid([
          Metric(
            title: 'One-time',
            value: _money(_deal['one_time_value']),
            detail: 'implementasi + one-time',
          ),

          Metric(
            title: 'Recurring',
            value: _money(_deal['recurring_value']),
            detail: 'langganan',
          ),

          Metric(
            title: 'Probabilitas',
            value: _deal['probability'] == null
                ? '—'
                : "${_deal['probability']}%",
            detail: _text(_deal['stage']),
          ),

          Metric(
            title: 'Status',
            value: _dealStatus(_deal['status']),
            detail: _text(_deal['product_line']),
          ),
        ]),

        const SizedBox(height: 16),

        _buildDealSummary(),

        const SizedBox(height: 16),

        _buildDealActivities(),

        const SizedBox(height: 16),

        _buildLastConversation(),

        const SizedBox(height: 16),

        _buildDraftWhatsApp(),

        const SizedBox(height: 16),

        _buildLineItems(),
      ],
    );
  }

  // ==========================================
  // RINGKASAN DEAL DAN TAHAP
  // ==========================================

  Widget _buildDealSummary() {
    return _card(
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Ringkasan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: DropdownButton<int>(
                    isExpanded: true,
                    value: selectedStageId,

                    hint: Text(_text(_deal['stage'])),

                    underline: Container(),

                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: primaryColor,
                    ),

                    onChanged: _busy || _stages.isEmpty
                        ? null
                        : (value) {
                            setState(() {
                              selectedStageId = value;
                            });
                          },

                    items: _stages.map((stage) {
                      return DropdownMenuItem<int>(
                        value: _id(stage['id']),
                        child: Text(
                          _stageLabel(stage),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),

            if (catalogError != null) _empty(catalogError!),

            Align(
              alignment: Alignment.centerRight,
              child: _primaryButton(
                'Pindah tahap',
                _busy ||
                        selectedStageId == null ||
                        selectedStageId == _id(_deal['stage_id'])
                    ? null
                    : _moveStage,
              ),
            ),

            const Divider(height: 20),

            _buildSummaryRow('Perusahaan', _text(_deal['company'])),

            _buildSummaryRow(
              'Kontak',
              _text(
                _deal['contact_name'] ??
                    _deal['contact_whatsapp'] ??
                    _deal['contact_phone'],
                'Nomor belum tersedia',
              ),
            ),

            _buildSummaryRow('Pipeline', _text(_deal['pipeline'])),

            _buildSummaryRow('Tahap', _text(_deal['stage'])),

            _buildSummaryRow('Sales owner', _ownerName),

            _buildSummaryRow(
              'Target closing',
              _text(_deal['expected_close_date']),
            ),

            _buildSummaryRow('Next action', _text(_deal['next_action'])),

            _buildSummaryRow('Kompetitor', _text(_deal['competitor'])),

            _buildSummaryRow('Alasan kalah', _text(_deal['lost_reason'])),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              title,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),

          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF252525),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DETAIL AKTIVITAS DEAL
  // ==========================================

  Widget _buildDealActivities() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Aktivitas',
            action: ElevatedButton.icon(
              onPressed: _busy ? null : _showTambahAktivitasDialog,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Aktivitas', style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),

          const Divider(height: 1),

          Padding(
            padding: const EdgeInsets.all(16),
            child: dealActivities.isEmpty
                ? Center(child: _empty('Belum ada aktivitas.'))
                : Column(
                    children: dealActivities.map((activity) {
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${_text(activity['kind'])}'
                          ' - '
                          '${_text(activity['body'])}',
                        ),
                        subtitle: Text(
                          'Jatuh tempo: '
                          '${_date(activity['due_at'])}',
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PERCAKAPAN TERAKHIR DEAL
  // ==========================================

  List<Map<String, dynamic>> get _matchingChats {
    String normalize(dynamic value) {
      return _text(value, '').replaceAll(RegExp(r'\D'), '');
    }

    final phones = [
      _deal['contact_phone'],
      _deal['contact_whatsapp'],
    ].map(normalize).where((value) => value.isNotEmpty).toSet();

    return chats
        .where((chat) => phones.contains(normalize(chat['wa_contact'])))
        .toList();
  }

  Widget _buildLastConversation() {
    final matching = _matchingChats;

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
                    'Percakapan terakhir',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),

                const SizedBox(width: 8),

                _badge(
                  matching.isEmpty
                      ? 'Belum terverifikasi'
                      : _chatStatus(matching.first['mode']),
                  orange: true,
                ),
              ],
            ),

            const SizedBox(height: 4),

            Text(
              'Pesan terbaru dari WhatsApp',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),

            const SizedBox(height: 12),

            Center(
              child: Text(
                matching.isEmpty
                    ? 'Tidak ditemukan pada daftar chat '
                          'terbaru. Buka Inbox untuk '
                          'memeriksa seluruh percakapan.'
                    : _text(matching.first['last_message']),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DRAFT WHATSAPP DEAL
  // ==========================================

  Widget _buildDraftWhatsApp() {
    final draft = _deal['draft'];

    return _card(
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Draft WhatsApp',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),

            const SizedBox(height: 12),

            Center(
              child: Text(
                draft == null
                    ? 'Belum ada draft pada detail '
                          'peluang ini. Buat dari menu '
                          'Tanya Asisten AI.'
                    : _text(
                        _map(draft)['body'] ?? _map(draft)['title'] ?? draft,
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // LINE ITEM PRODUK
  // ==========================================

  Widget _buildLineItems() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Line item',
            action: ElevatedButton.icon(
              onPressed: _busy ? null : () => _showTambahLineItemDialog(),

              icon: const Icon(Icons.add, size: 16),

              label: const Text('Item produk', style: TextStyle(fontSize: 12)),

              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),

          const Divider(height: 1),

          if (lineItems.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: _empty('Belum ada line item.'),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Produk')),
                  DataColumn(label: Text('Qty')),
                  DataColumn(label: Text('Harga')),
                  DataColumn(label: Text('One-time')),
                  DataColumn(label: Text('Recurring')),
                  DataColumn(label: Text('Aksi')),
                ],

                rows: lineItems.map((item) {
                  return DataRow(
                    cells: [
                      DataCell(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _text(item['product']),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            Text(
                              '${_text(item['package'], 'Tanpa paket')}'
                              ' • '
                              '${_interval(item['billing_interval'])}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),

                      DataCell(Text(_text(item['quantity']))),

                      DataCell(Text(_money(item['unit_price']))),

                      DataCell(Text(_money(item['one_time_total']))),

                      DataCell(Text(_money(item['recurring_amount']))),

                      DataCell(
                        Row(
                          children: [
                            _button(
                              'Ubah',
                              _busy
                                  ? null
                                  : () => _showTambahLineItemDialog(item),
                            ),

                            const SizedBox(width: 4),

                            _button(
                              'Hapus',
                              _busy ? null : () => _deleteItem(item),
                              color: Colors.red,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================
  // DIALOG KONFIRMASI
  // ==========================================

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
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
                onPressed: () {
                  Navigator.pop(ctx, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Lanjut'),
              ),
            ],
          ),
        ) ??
        false;
  }

  // ==========================================
  // AMBIL DEAL
  // ==========================================

  Future<void> _assignDeal() async {
    final userId = _id(_map(_home['user'])['id']);

    final dealId = selectedDealId;

    if (userId == null || dealId == null) {
      _notify('ID pengguna atau deal tidak tersedia.');
      return;
    }

    final confirmed = await _confirm(
      'Ambil deal?',
      'Sales owner akan diubah menjadi '
          'akun yang sedang login.',
    );

    if (!confirmed || !mounted) return;

    await _mutate(
      () => HomeService.assignDeal(dealId, userId),
      'Deal berhasil diambil.',
    );
  }

  // ==========================================
  // PINDAH TAHAP DEAL
  // ==========================================

  Future<void> _moveStage() async {
    final dealId = selectedDealId;
    final stageId = selectedStageId;

    if (dealId == null || stageId == null) {
      return;
    }

    final stage = _stages.firstWhere((item) => _id(item['id']) == stageId);

    String? reason;

    if (_text(stage['name']).toLowerCase() == 'lost' ||
        stage['is_lost'] == true) {
      final values = await _form(
        'ALASAN KALAH',
        {'Alasan kalah': ''},
        requiredFields: ['Alasan kalah'],
      );

      if (values == null || !mounted) return;

      reason = values['Alasan kalah'];
    } else {
      final confirmed = await _confirm(
        'Pindah tahap?',
        'Deal akan dipindahkan ke '
            '${_stageLabel(stage)}.',
      );

      if (!confirmed) return;
    }

    if (!mounted) return;

    await _mutate(
      () => HomeService.moveStage(dealId, stageId, lostReason: reason),
      'Tahap berhasil diperbarui.',
    );
  }

  // ==========================================
  // FORM DIALOG
  // ==========================================

  Future<Map<String, String>?> _form(
    String title,
    Map<String, String> initial, {
    List<String> requiredFields = const [],
    Map<String, String> hints = const {},
  }) async {
    final controllers = initial.map(
      (key, value) => MapEntry(key, TextEditingController(text: value)),
    );

    final formKey = GlobalKey<FormState>();

    try {
      return await showDialog<Map<String, String>>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),

          contentPadding: const EdgeInsets.all(16),

          title: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF335C53),
            ),
          ),

          content: SizedBox(
            width: MediaQuery.of(ctx).size.width,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final field in controllers.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextFormField(
                          controller: field.value,

                          decoration: InputDecoration(
                            labelText: field.key,
                            helperText: hints[field.key],
                            border: const OutlineInputBorder(),
                          ),

                          validator: (value) {
                            if (requiredFields.contains(field.key) &&
                                (value ?? '').trim().isEmpty) {
                              return 'Wajib diisi';
                            }

                            return null;
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          actions: [
            _button('Batal', () => Navigator.pop(ctx)),

            _primaryButton('Simpan', () {
              if (!formKey.currentState!.validate()) {
                return;
              }

              Navigator.pop(
                ctx,
                controllers.map(
                  (key, value) => MapEntry(key, value.text.trim()),
                ),
              );
            }),
          ],
        ),
      );
    } finally {
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
  }

  // ==========================================
  // UBAH DEAL
  // ==========================================

  Future<void> _editDeal() async {
    final id = selectedDealId;

    if (id == null) return;

    final fields = await _form(
      'UBAH DEAL',
      {
        'Nama deal': _text(_deal['name'], ''),
        'Target closing': _text(_deal['expected_close_date'], ''),
        'Next action': _text(_deal['next_action'], ''),
        'Next action pada': _text(_deal['next_action_at'], ''),
      },

      requiredFields: ['Nama deal'],

      hints: {
        'Target closing': 'YYYY-MM-DD',
        'Next action pada': 'Format tanggal ISO',
      },
    );

    if (fields == null || !mounted) return;

    final date = fields['Target closing']!;
    final actionAt = fields['Next action pada']!;

    if ((date.isNotEmpty &&
            (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
                DateTime.tryParse(date) == null)) ||
        (actionAt.isNotEmpty && DateTime.tryParse(actionAt) == null)) {
      _notify('Format tanggal tidak sesuai.');
      return;
    }

    await _mutate(
      () => HomeService.updateDeal(id, {
        'name': fields['Nama deal'],

        'expected_close_date': date.isEmpty ? null : date,

        'next_action': fields['Next action']!.isEmpty
            ? null
            : fields['Next action'],

        'next_action_at': actionAt.isEmpty ? null : actionAt,
      }),
      'Deal berhasil diperbarui.',
    );
  }

  // ==========================================
  // TAMBAH AKTIVITAS
  // ==========================================

  Future<void> _showTambahAktivitasDialog() async {
    final id = selectedDealId;

    if (id == null) return;

    final fields = await _form(
      'AKTIVITAS DEAL',
      {'Catatan': '', 'Jatuh tempo': ''},

      requiredFields: ['Catatan'],

      hints: {'Jatuh tempo': 'ISO, mis. 2026-12-16T09:00:00+07:00'},
    );

    if (fields == null || !mounted) return;

    final due = fields['Jatuh tempo']!;

    if (due.isNotEmpty && DateTime.tryParse(due) == null) {
      _notify('Format jatuh tempo tidak sesuai.');
      return;
    }

    await _mutate(
      () => HomeService.addActivity({
        'deal_id': id,

        'company_id': ?_deal['company_id'],
        'lead_id': ?_deal['lead_id'],
        'contact_id': ?_deal['contact_id'],

        'kind': 'task',

        'body': fields['Catatan'],

        if (due.isNotEmpty) 'due_at': due,
      }),

      'Aktivitas berhasil disimpan.',
    );
  }

  // ==========================================
  // HAPUS LINE ITEM
  // ==========================================

  Future<void> _deleteItem(Map<String, dynamic> item) async {
    final id = _id(item['id']);

    if (id == null) {
      _notify('ID item tidak tersedia.');
      return;
    }

    final confirmed = await _confirm(
      'Hapus line item?',
      'Produk ${_text(item['product'])} '
          'akan dihapus dari deal di server.',
    );

    if (!confirmed || !mounted) return;

    await _mutate(
      () => HomeService.deleteLineItem(id),
      'Line item berhasil dihapus.',
    );
  }

  // ==========================================
  // TAMBAH DAN UBAH LINE ITEM
  // ==========================================

  Future<void> _showTambahLineItemDialog([Map<String, dynamic>? item]) async {
    final dealId = selectedDealId;

    if (dealId == null || _busy) return;

    setState(() => _busy = true);

    List<Map<String, dynamic>> products;

    // PRODUK ASLI DARI BACKEND
    try {
      products = await HomeService.fetchProducts();
    } catch (error) {
      _notify(_error(error));
      return;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }

    if (!mounted || selectedDealId != dealId) {
      return;
    }

    final unique = <int, Map<String, dynamic>>{};

    for (final product in products) {
      final id = _id(product['id']);

      if (id != null) {
        unique[id] = product;
      }
    }

    final productId = _id(item?['product_id']);

    if (item != null && productId != null && !unique.containsKey(productId)) {
      unique[productId] = {'id': productId, 'name': item['product']};
    }

    if (unique.isEmpty) {
      _notify('Daftar produk belum tersedia.');
      return;
    }

    int? selectedProduct = productId != null && unique.containsKey(productId)
        ? productId
        : null;

    int? selectedPackage = _id(item?['package_id']);

    Future<List<Map<String, dynamic>>>? packageFuture = selectedProduct == null
        ? null
        : HomeService.fetchPackages(selectedProduct);

    final desc = TextEditingController(text: _text(item?['description'], ''));

    final qty = TextEditingController(text: _text(item?['quantity'], '1'));

    final price = TextEditingController(text: _text(item?['unit_price'], '0'));

    final discount = TextEditingController(text: _text(item?['discount'], '0'));

    final impl = TextEditingController(
      text: _text(item?['implementation_fee'], '0'),
    );

    String revenue = _text(item?['revenue_type'], 'recurring');

    if (!['recurring', 'one_time'].contains(revenue)) {
      revenue = 'recurring';
    }

    String interval = _text(item?['billing_interval'], 'monthly');

    if (interval == 'yearly') {
      interval = 'annual';
    }

    if (!['monthly', 'annual', 'one_time'].contains(interval)) {
      interval = 'monthly';
    }

    if (revenue == 'one_time') {
      interval = 'one_time';
    } else if (interval == 'one_time') {
      interval = 'monthly';
    }

    String? formError;

    bool packagesReady = false;

    final formKey = GlobalKey<FormState>();

    Map<String, dynamic>? body;

    try {
      body = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, change) {
            Widget field(
              String label,
              TextEditingController controller, {
              bool numeric = false,
            }) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextFormField(
                  controller: controller,

                  keyboardType: numeric
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text,

                  decoration: InputDecoration(
                    labelText: label,
                    border: const OutlineInputBorder(),
                  ),

                  validator: (value) {
                    if (!numeric) return null;

                    final number = num.tryParse(value ?? '');

                    if (number == null || !number.isFinite || number < 0) {
                      return 'Masukkan angka yang valid';
                    }

                    return null;
                  },
                ),
              );
            }

            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),

              contentPadding: const EdgeInsets.all(16),

              title: Text(
                item == null ? 'TAMBAH LINE ITEM' : 'UBAH LINE ITEM',

                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF335C53),
                ),
              ),

              content: SizedBox(
                width: MediaQuery.of(ctx).size.width,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        // PRODUK
                        DropdownButtonFormField<int>(
                          initialValue: selectedProduct,
                          isExpanded: true,

                          decoration: const InputDecoration(
                            labelText: 'Produk',
                            border: OutlineInputBorder(),
                          ),

                          items: unique.entries.map((product) {
                            return DropdownMenuItem<int>(
                              value: product.key,

                              child: Text(
                                _text(
                                  product.value['name'] ??
                                      product.value['title'],
                                  'Produk ${product.key}',
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),

                          onChanged: (value) {
                            change(() {
                              selectedProduct = value;
                              selectedPackage = null;
                              packagesReady = false;

                              packageFuture = value == null
                                  ? null
                                  : HomeService.fetchPackages(value);
                            });
                          },

                          validator: (value) {
                            return value == null ? 'Pilih produk' : null;
                          },
                        ),

                        const SizedBox(height: 12),

                        // PAKET SESUAI PRODUK
                        if (packageFuture != null)
                          FutureBuilder<List<Map<String, dynamic>>>(
                            future: packageFuture,

                            builder: (context, snapshot) {
                              if (snapshot.connectionState !=
                                  ConnectionState.done) {
                                packagesReady = false;

                                return const LinearProgressIndicator();
                              }

                              if (snapshot.hasError) {
                                packagesReady = false;

                                return Column(
                                  children: [
                                    Text(
                                      'Gagal memuat paket: '
                                      '${_error(snapshot.error!)}',
                                    ),

                                    TextButton(
                                      onPressed: () {
                                        change(() {
                                          packageFuture =
                                              HomeService.fetchPackages(
                                                selectedProduct!,
                                              );
                                        });
                                      },

                                      child: const Text('Coba lagi'),
                                    ),
                                  ],
                                );
                              }

                              final packages = <int, Map<String, dynamic>>{};

                              for (final package in snapshot.data ?? []) {
                                final id = _id(package['id']);

                                if (id != null) {
                                  packages[id] = package;
                                }
                              }

                              if (selectedPackage != null &&
                                  !packages.containsKey(selectedPackage)) {
                                if (item != null &&
                                    selectedProduct == productId &&
                                    selectedPackage ==
                                        _id(item['package_id'])) {
                                  packages[selectedPackage!] = {
                                    'name': item['package'],
                                  };
                                } else {
                                  selectedPackage = null;
                                }
                              }

                              packagesReady = true;

                              return DropdownButtonFormField<int>(
                                key: ValueKey(selectedProduct),

                                initialValue: selectedPackage ?? 0,

                                isExpanded: true,

                                decoration: const InputDecoration(
                                  labelText: 'Paket',
                                  border: OutlineInputBorder(),
                                ),

                                items: [
                                  const DropdownMenuItem<int>(
                                    value: 0,
                                    child: Text('Tanpa paket'),
                                  ),

                                  ...packages.entries.map((package) {
                                    return DropdownMenuItem<int>(
                                      value: package.key,

                                      child: Text(
                                        _text(
                                          package.value['name'],
                                          'Paket ${package.key}',
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }),
                                ],

                                onChanged: (value) {
                                  change(() {
                                    selectedPackage = value == 0 ? null : value;
                                  });
                                },
                              );
                            },
                          ),

                        const SizedBox(height: 12),

                        field('Deskripsi', desc),

                        field('Jumlah', qty, numeric: true),

                        field('Harga satuan (IDR)', price, numeric: true),

                        field('Diskon (IDR)', discount, numeric: true),

                        field('Biaya implementasi (IDR)', impl, numeric: true),

                        // JENIS PENDAPATAN
                        DropdownButtonFormField<String>(
                          initialValue: revenue,

                          decoration: const InputDecoration(
                            labelText: 'Jenis pendapatan',
                            border: OutlineInputBorder(),
                          ),

                          items: const [
                            DropdownMenuItem(
                              value: 'recurring',
                              child: Text('Recurring'),
                            ),

                            DropdownMenuItem(
                              value: 'one_time',
                              child: Text('One-time'),
                            ),
                          ],

                          onChanged: (value) {
                            if (value == null) return;

                            change(() {
                              revenue = value;

                              interval = value == 'one_time'
                                  ? 'one_time'
                                  : 'monthly';
                            });
                          },
                        ),

                        const SizedBox(height: 12),

                        // INTERVAL
                        DropdownButtonFormField<String>(
                          key: ValueKey(revenue),

                          initialValue: interval,

                          decoration: const InputDecoration(
                            labelText: 'Interval',
                            border: OutlineInputBorder(),
                          ),

                          items: revenue == 'one_time'
                              ? const [
                                  DropdownMenuItem(
                                    value: 'one_time',
                                    child: Text('Sekali'),
                                  ),
                                ]
                              : const [
                                  DropdownMenuItem(
                                    value: 'monthly',
                                    child: Text('Bulanan'),
                                  ),

                                  DropdownMenuItem(
                                    value: 'annual',
                                    child: Text('Tahunan'),
                                  ),
                                ],

                          onChanged: (value) {
                            if (value != null) {
                              change(() {
                                interval = value;
                              });
                            }
                          },
                        ),

                        if (formError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              formError!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              actions: [
                _button('Batal', () => Navigator.pop(ctx)),

                _primaryButton('Simpan', () {
                  if (!formKey.currentState!.validate()) {
                    return;
                  }

                  final quantity = int.tryParse(qty.text);

                  if (quantity == null || quantity <= 0) {
                    change(() {
                      formError =
                          'Jumlah harus berupa '
                          'bilangan bulat positif.';
                    });

                    return;
                  }

                  if (!packagesReady) {
                    change(() {
                      formError =
                          'Daftar paket belum '
                          'berhasil dimuat.';
                    });

                    return;
                  }

                  Navigator.pop(ctx, <String, dynamic>{
                    'product_id': selectedProduct,

                    'package_id': selectedPackage,

                    'description': desc.text.trim(),

                    'quantity': quantity,

                    'unit_price': double.parse(price.text),

                    'discount': double.parse(discount.text),

                    'implementation_fee': double.parse(impl.text),

                    'revenue_type': revenue,

                    'billing_interval': interval,
                  });
                }),
              ],
            );
          },
        ),
      );
    } finally {
      for (final controller in [desc, qty, price, discount, impl]) {
        controller.dispose();
      }
    }

    if (body == null || !mounted || selectedDealId != dealId) {
      return;
    }

    final payload = body;

    // TAMBAH ITEM KE SERVER
    if (item == null) {
      await _mutate(
        () => HomeService.addLineItem(dealId, payload),
        'Line item berhasil ditambahkan.',
      );

      // UBAH ITEM DI SERVER
    } else {
      final id = _id(item['id']);

      if (id == null) {
        _notify('ID line item tidak tersedia.');
        return;
      }

      await _mutate(
        () => HomeService.updateLineItem(id, payload),
        'Line item berhasil diperbarui.',
      );
    }
  }
}
