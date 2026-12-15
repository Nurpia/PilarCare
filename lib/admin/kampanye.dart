import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/kampanye_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

class KampanyePage extends StatefulWidget {
  const KampanyePage({super.key});

  @override
  State<KampanyePage> createState() => _KampanyePageState();
}

class _KampanyePageState extends State<KampanyePage> {
  bool isLoading = false;
  bool _saving = false;
  bool _preparing = false;

  String? errorMessage;

  List<Map<String, dynamic>>? apiCampaigns;

  Map<String, dynamic> summary = {};

  int? activeCampaigns;

  Timer? _refreshTimer;

  bool get _busy => isLoading || _saving || _preparing;

  // ==========================================
  // INITIAL LOAD DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    loadCampaigns();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted ||
          _busy ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      loadCampaigns();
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

  String _count(dynamic value) {
    final number = num.tryParse(value?.toString() ?? '');

    if (number == null || !number.isFinite) {
      return '—';
    }

    return number
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  }

  String _money(dynamic value) {
    final number = _count(value);

    if (number == '—') return '—';

    return 'Rp $number';
  }

  String _statusLabel(dynamic value) {
    switch (_text(value, '').toLowerCase()) {
      case 'draft':
        return 'Draft';

      case 'active':
        return 'Aktif';

      case 'paused':
        return 'Dijeda';

      case 'completed':
        return 'Selesai';

      case 'cancelled':
      case 'canceled':
        return 'Dibatalkan';

      default:
        return _text(value);
    }
  }

  String _channelLabel(dynamic value) {
    switch (_text(value, '').toLowerCase()) {
      case 'whatsapp':
        return 'WhatsApp';

      case 'email':
        return 'Email';

      default:
        return _text(value);
    }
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

    return '${date.day} '
        '${months[date.month - 1]} '
        '${date.year}';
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
  // LOAD DATA KAMPANYE
  // ==========================================

  Future<void> loadCampaigns() async {
    if (!mounted || isLoading) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final results = await Future.wait<Object>([
        KampanyeService.fetchCampaigns(),

        KampanyeService.fetchCampaigns(status: 'active'),

        KampanyeService.fetchMarketingDashboard(),
      ]);

      if (!mounted) return;

      setState(() {
        apiCampaigns = results[0] as List<Map<String, dynamic>>;

        activeCampaigns = (results[1] as List<Map<String, dynamic>>).length;

        summary = results[2] as Map<String, dynamic>;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = _error(error);
      });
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

  Widget _card(Widget child) {
    return Card(
      color: Colors.white,
      elevation: 1,

      margin: const EdgeInsets.only(bottom: 12),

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

  Widget _statusBadge(dynamic status) {
    final active = status == 'active';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),

      decoration: BoxDecoration(
        color: active ? const Color(0xFFE5F4F1) : Colors.grey.shade200,

        borderRadius: BorderRadius.circular(6),
      ),

      child: Text(
        _statusLabel(status),

        style: TextStyle(
          fontSize: 11,

          fontWeight: FontWeight.w600,

          color: active ? primaryColor : Colors.grey.shade700,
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

  Widget _detailItem(String title, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            title,

            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),

          const SizedBox(height: 4),

          SelectableText(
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
            onRefresh: loadCampaigns,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              children: [
                Text(
                  'Kelompokkan prospek untuk kampanye. '
                  'Halaman ini hanya perencanaan; '
                  'pesan tidak dikirim otomatis.',

                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),

                const SizedBox(height: 16),

                // METRIK KAMPANYE
                _buildMetrics(),

                const SizedBox(height: 16),

                // TOMBOL TAMBAH KAMPANYE
                Align(
                  alignment: Alignment.centerLeft,

                  child: _actionButton(
                    '+ Kampanye',

                    _busy ? null : () => _showCampaignForm(),
                  ),
                ),

                const SizedBox(height: 16),

                // ERROR
                if (errorMessage != null) _buildError(),

                // DAFTAR KAMPANYE
                if (apiCampaigns == null && isLoading)
                  _loading()
                else if (apiCampaigns != null)
                  if (apiCampaigns!.isEmpty)
                    _card(
                      _empty(
                        'Belum ada kampanye. '
                        'Klik + Kampanye untuk mulai.',
                      ),
                    )
                  else
                    ...apiCampaigns!.map(_buildCampaignCard),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // METRIK DINAMIS DARI API
  // ==========================================

  Widget _buildMetrics() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GridView.count(
          crossAxisCount: constraints.maxWidth >= 750 ? 3 : 2,

          shrinkWrap: true,

          physics: const NeverScrollableScrollPhysics(),

          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.15,

          children: [
            // JUMLAH KAMPANYE
            Metric(
              title: 'Kampanye',

              value: _count(summary['campaigns']),

              detail: '${_count(activeCampaigns)} aktif',
            ),

            // TOTAL ANGGOTA
            Metric(
              title: 'Total anggota',

              value: _count(summary['campaign_members']),

              detail: 'perusahaan/lead',
            ),

            // REVENUE ATRIBUSI
            Metric(
              title: 'Revenue atribusi',

              value: _money(summary['campaign_revenue']),

              detail: 'dari deal menang',
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // ERROR STATE
  // ==========================================

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(14),

      margin: const EdgeInsets.only(bottom: 12),

      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            errorMessage ?? '',

            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),

          TextButton(
            onPressed: _busy ? null : loadCampaigns,

            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CARD DAFTAR KAMPANYE
  // ==========================================

  Widget _buildCampaignCard(Map<String, dynamic> campaign) {
    return _card(
      Padding(
        padding: const EdgeInsets.all(14),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Expanded(
                  child: Text(
                    _text(campaign['name']),

                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                _statusBadge(campaign['status']),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              'Channel: '
              '${_channelLabel(campaign['channel'])}',

              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),

            const SizedBox(height: 4),

            Text(
              'Segmen: '
              '${_text(campaign['segment'])}',

              style: const TextStyle(fontSize: 12),
            ),

            if (campaign['created_at'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),

                child: Text(
                  'Dibuat: '
                  '${_formatDate(campaign['created_at'])}',

                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),

            const Divider(height: 22),

            Wrap(
              spacing: 12,
              runSpacing: 8,

              children: [
                Text(
                  'Anggota: '
                  '${_count(campaign['member_count'])}',

                  style: const TextStyle(fontSize: 12),
                ),

                Text(
                  'Revenue: '
                  '${_money(campaign['revenue'])}',

                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Align(
              alignment: Alignment.centerRight,

              child: _actionButton(
                'Detail',

                _busy ? null : () => _showCampaignDetail(campaign),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // FORM TAMBAH DAN EDIT KAMPANYE
  // ==========================================

  Future<void> _showCampaignForm({Map<String, dynamic>? campaign}) async {
    if (!mounted || _busy) return;

    final isEdit = campaign != null;
    final campaignId = _id(campaign?['id']);

    if (isEdit && campaignId == null) {
      _notify('ID kampanye tidak tersedia.');
      return;
    }

    setState(() {
      _preparing = true;
    });

    try {
      final products = isEdit
          ? <Map<String, dynamic>>[]
          : await KampanyeService.fetchProducts();

      if (!mounted) return;

      String name = _text(campaign?['name'], '');

      String segment = _text(campaign?['segment'], '');

      String message = _text(campaign?['message'], '');

      int productId = 0;

      final formKey = GlobalKey<FormState>();

      final result = await showDialog<Map<String, dynamic>>(
        context: context,

        builder: (ctx) {
          return AlertDialog(
            title: Text(isEdit ? 'Edit Kampanye' : 'Tambah Kampanye'),

            content: SizedBox(
              width: double.maxFinite,

              child: SingleChildScrollView(
                child: Form(
                  key: formKey,

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      // NAMA KAMPANYE
                      TextFormField(
                        initialValue: name,

                        decoration: _inputDecoration('Nama kampanye'),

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

                      const SizedBox(height: 14),

                      // PILIH PRODUK
                      if (!isEdit) ...[
                        DropdownButtonFormField<int>(
                          initialValue: productId,

                          isExpanded: true,

                          decoration: _inputDecoration('Produk'),

                          items: [
                            const DropdownMenuItem<int>(
                              value: 0,

                              child: Text('Tidak dipilih'),
                            ),

                            ...products
                                .where(
                                  (product) => (_id(product['id']) ?? 0) > 0,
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
                          ],

                          onChanged: (value) {
                            productId = value ?? 0;
                          },
                        ),

                        const SizedBox(height: 14),
                      ],

                      // SEGMEN
                      TextFormField(
                        initialValue: segment,

                        decoration: _inputDecoration(
                          'Segmen',

                          hint: 'Contoh: Klinik pratama',
                        ),

                        onChanged: (value) {
                          segment = value;
                        },
                      ),

                      const SizedBox(height: 14),

                      // STATUS
                      _detailItem(
                        'Status',

                        isEdit ? _statusLabel(campaign['status']) : 'Draft',
                      ),

                      // CHANNEL
                      _detailItem(
                        'Channel',

                        isEdit
                            ? _channelLabel(campaign['channel'])
                            : 'WhatsApp',
                      ),

                      // PESAN
                      TextFormField(
                        initialValue: message,

                        minLines: 4,
                        maxLines: 7,

                        decoration: _inputDecoration(
                          'Pesan kampanye',

                          hint: 'Masukkan rancangan pesan...',
                        ),

                        onChanged: (value) {
                          message = value;
                        },
                      ),

                      const SizedBox(height: 12),

                      Container(
                        width: double.infinity,

                        padding: const EdgeInsets.all(12),

                        decoration: BoxDecoration(
                          color: const Color(0xFFE5F4F1),

                          borderRadius: BorderRadius.circular(8),
                        ),

                        child: const Text(
                          'Kampanye hanya digunakan '
                          'untuk perencanaan. '
                          'Pesan tidak dikirim otomatis.',

                          style: TextStyle(fontSize: 11, color: primaryColor),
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

              _primaryButton('Simpan', () {
                if (!formKey.currentState!.validate()) {
                  return;
                }

                Navigator.pop(ctx, {
                  'name': name.trim(),

                  'segment': segment.trim(),

                  'message': message.trim(),

                  if (!isEdit && productId > 0) 'product_id': productId,
                });
              }),
            ],
          );
        },
      );

      if (!mounted || result == null) return;

      await _save(
        () async {
          if (isEdit) {
            await KampanyeService.updateCampaign(
              campaignId: campaignId!,
              data: result,
            );
          } else {
            await KampanyeService.createCampaign(
              name: _text(result['name'], ''),

              productId: _id(result['product_id']),

              segment: _text(result['segment'], ''),

              message: _text(result['message'], ''),
            );
          }
        },

        isEdit ? 'Kampanye berhasil diperbarui.' : 'Kampanye berhasil dibuat.',
      );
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
  // DETAIL KAMPANYE
  // ==========================================

  Future<void> _showCampaignDetail(Map<String, dynamic> campaign) async {
    if (!mounted || _busy) return;

    final campaignId = _id(campaign['id']);

    if (campaignId == null) {
      _notify('ID kampanye tidak tersedia.');
      return;
    }

    setState(() {
      _preparing = true;
    });

    Map<String, dynamic> detail = {};

    String? action;

    try {
      final response = await KampanyeService.fetchCampaignDetail(campaignId);

      if (!mounted) return;

      final rawCampaign = response['campaign'];

      detail = <String, dynamic>{
        ...campaign,

        ...(rawCampaign is Map
            ? Map<String, dynamic>.from(rawCampaign)
            : response),
      };

      final rawMembers = response['members'] ?? detail['members'];

      final members = rawMembers is List
          ? rawMembers.whereType<Map>().map((item) {
              return Map<String, dynamic>.from(item);
            }).toList()
          : <Map<String, dynamic>>[];

      action = await showDialog<String>(
        context: context,

        builder: (ctx) {
          return AlertDialog(
            title: const Text('Detail Kampanye'),

            content: SizedBox(
              width: double.maxFinite,

              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    _detailItem('Nama kampanye', detail['name']),

                    _detailItem('Status', _statusLabel(detail['status'])),

                    _detailItem('Channel', _channelLabel(detail['channel'])),

                    _detailItem('Segmen', detail['segment']),

                    _detailItem('Pesan kampanye', detail['message']),

                    _detailItem(
                      'Tanggal dibuat',

                      _formatDate(detail['created_at']),
                    ),

                    const Divider(),

                    const Text(
                      'Anggota Kampanye',

                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    if (rawMembers is! List)
                      _empty(
                        'Daftar anggota belum tersedia '
                        'pada respons detail.',
                      )
                    else if (members.isEmpty)
                      _empty('Belum ada anggota.')
                    else
                      ...members.map(
                        (member) => ListTile(
                          contentPadding: EdgeInsets.zero,

                          leading: const Icon(
                            Icons.business_outlined,
                            color: primaryColor,
                          ),

                          title: Text(
                            _text(
                              member['company_name'] ?? member['company'],

                              'Anggota '
                              '#${_text(member['id'])}',
                            ),

                            style: const TextStyle(fontSize: 12),
                          ),

                          subtitle: Text(
                            _text(member['status']),

                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),

                    const Divider(),

                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,

                      title: const Text(
                        'Informasi tambahan',

                        style: TextStyle(fontSize: 12),
                      ),

                      children: [
                        SelectableText(
                          const JsonEncoder.withIndent('  ').convert(response),

                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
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

              _actionButton('Edit', () => Navigator.pop(ctx, 'edit')),

              _primaryButton(
                '+ Anggota',

                () => Navigator.pop(ctx, 'add_member'),
              ),
            ],
          );
        },
      );
    } catch (error) {
      _notify('Gagal memuat detail: ${_error(error)}');
    } finally {
      if (mounted) {
        setState(() {
          _preparing = false;
        });
      }
    }

    if (!mounted) return;

    if (action == 'edit') {
      await _showCampaignForm(campaign: detail);
    } else if (action == 'add_member') {
      await _showAddMember(campaignId);
    }
  }

  // ==========================================
  // PILIH PERUSAHAAN
  // ==========================================

  Future<Map<String, dynamic>?> _pickCompany() async {
    if (!mounted) return null;

    String query = '';

    var future = KampanyeService.fetchCompanies();

    return showDialog<Map<String, dynamic>>(
      context: context,

      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            void search() {
              updateDialog(() {
                future = KampanyeService.fetchCompanies(query: query);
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
                        hintText: 'Cari perusahaan',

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

                    const SizedBox(height: 10),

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

                                    fontWeight: FontWeight.w600,
                                  ),
                                ),

                                subtitle: Text(_text(company['product_line'])),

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
  // TAMBAH ANGGOTA KAMPANYE
  // ==========================================

  Future<void> _showAddMember(int campaignId) async {
    if (!mounted || _busy) return;

    setState(() {
      _preparing = true;
    });

    try {
      final company = await _pickCompany();

      if (!mounted || company == null) return;

      final companyId = _id(company['id']);

      if (companyId == null) {
        _notify('ID perusahaan tidak tersedia.');

        return;
      }

      String notes = '';

      final confirmed = await showDialog<bool>(
        context: context,

        builder: (ctx) {
          return AlertDialog(
            title: const Text('Tambah Anggota'),

            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  _detailItem('Perusahaan', company['name']),

                  _detailItem('Status', 'Direncanakan'),

                  TextField(
                    maxLines: 3,

                    decoration: _inputDecoration('Catatan (opsional)'),

                    onChanged: (value) {
                      notes = value;
                    },
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'Pastikan perusahaan belum menjadi '
                    'anggota kampanye ini. Penambahan '
                    'anggota tidak mengirim pesan.',

                    style: TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),

            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),

                child: const Text('Batal'),
              ),

              _primaryButton('Tambah', () => Navigator.pop(ctx, true)),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) {
        return;
      }

      await _save(() async {
        await KampanyeService.addMember(
          campaignId: campaignId,
          companyId: companyId,

          notes: notes.trim().isEmpty ? null : notes.trim(),
        );
      }, 'Anggota berhasil ditambahkan.');
    } catch (error) {
      _notify('Gagal menambahkan anggota: ${_error(error)}');
    } finally {
      if (mounted) {
        setState(() {
          _preparing = false;
        });
      }
    }
  }

  // ==========================================
  // SIMPAN DAN REFRESH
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

      await loadCampaigns();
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
