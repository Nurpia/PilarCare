import 'dart:async';

import 'package:flutter/material.dart';

import '../services/info_perusahaan_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

class InfoPerusahaanPage extends StatefulWidget {
  const InfoPerusahaanPage({super.key});

  @override
  State<InfoPerusahaanPage> createState() => _InfoPerusahaanPageState();
}

class _InfoPerusahaanPageState extends State<InfoPerusahaanPage> {
  List<InfoTopik>? _topics;

  bool _loading = false;
  bool _editing = false;

  String? _errorMessage;

  Timer? _refreshTimer;

  bool get _busy => _loading || _editing;

  // ==========================================
  // INITIAL LOAD DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    loadInfo();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted ||
          _busy ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      loadInfo();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();

    super.dispose();
  }

  // ==========================================
  // AMBIL DATA INFO PERUSAHAAN
  // ==========================================

  Future<void> loadInfo() async {
    if (!mounted || _busy) return;

    setState(() {
      _loading = true;
    });

    try {
      final result = await InfoPerusahaanService.fetchInfo();

      if (!mounted) return;

      setState(() {
        _topics = result;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = ConversationStore.describeError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ==========================================
  // NORMALISASI NAMA TOPIK
  // ==========================================

  String _normalizedTopic(String topic) {
    return topic.trim().toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
  }

  // ==========================================
  // JUDUL TOPIK
  // ==========================================

  String _topicTitle(InfoTopik item) {
    final topic = _normalizedTopic(item.topic);

    switch (topic) {
      case 'contact':
      case 'kontak':
        return 'Kontak';

      case 'address':
      case 'alamat':
        return 'Alamat';

      case 'hours':
      case 'working_hours':
      case 'business_hours':
      case 'operating_hours':
      case 'jam_kerja':
        return 'Jam Kerja';

      case 'general':
      case 'general_info':
      case 'informasi_umum':
      case 'info_umum':
        return 'Informasi Umum';

      default:
        final label = item.label?.trim() ?? '';

        if (label.isNotEmpty) {
          return label;
        }

        return topic
            .split('_')
            .map((word) {
              if (word.isEmpty) return word;

              return word[0].toUpperCase() + word.substring(1);
            })
            .join(' ');
    }
  }

  // ==========================================
  // ICON TOPIK
  // ==========================================

  IconData _topicIcon(InfoTopik item) {
    switch (_normalizedTopic(item.topic)) {
      case 'contact':
      case 'kontak':
        return Icons.phone_outlined;

      case 'address':
      case 'alamat':
        return Icons.location_on_outlined;

      case 'hours':
      case 'working_hours':
      case 'business_hours':
      case 'operating_hours':
      case 'jam_kerja':
        return Icons.access_time;

      case 'general':
      case 'general_info':
      case 'informasi_umum':
      case 'info_umum':
        return Icons.business_outlined;

      default:
        return Icons.info_outline;
    }
  }

  // ==========================================
  // NOTIFIKASI
  // ==========================================

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),

        backgroundColor: isError ? Colors.red.shade700 : primaryColor,
      ),
    );
  }

  // ==========================================
  // HELPER CARD
  // ==========================================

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

  // ==========================================
  // HELPER TOMBOL
  // ==========================================

  Widget _primaryButton(String label, VoidCallback? onPressed) {
    return ElevatedButton(
      onPressed: onPressed,

      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),

      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  // ==========================================
  // BUILD HALAMAN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final topics = _topics ?? [];

    return Column(
      children: [
        if (_busy)
          const LinearProgressIndicator(color: primaryColor, minHeight: 2),

        Expanded(
          child: RefreshIndicator(
            color: primaryColor,
            onRefresh: loadInfo,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              children: [
                // INFORMASI HALAMAN
                Text(
                  'Asisten menggunakan informasi perusahaan '
                  'di bawah sebagai sumber jawaban. '
                  'Topik yang kosong dapat menyebabkan '
                  'pertanyaan diteruskan kepada petugas.',

                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 16),

                // ERROR
                if (_errorMessage != null) _buildError(),

                // LOADING AWAL
                if (_topics == null && _loading)
                  const Padding(
                    padding: EdgeInsets.all(30),

                    child: Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    ),
                  )
                else if (_topics != null) ...[
                  // KELENGKAPAN INFORMASI
                  _buildCompleteness(topics),

                  const SizedBox(height: 8),

                  // DAFTAR TOPIK
                  if (topics.isEmpty)
                    _card(
                      const Padding(
                        padding: EdgeInsets.all(24),

                        child: Center(
                          child: Text(
                            'Belum ada informasi perusahaan.',

                            textAlign: TextAlign.center,

                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ),
                      ),
                    )
                  else
                    ...topics.map(_buildTopicCard),
                ],

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // KARTU KELENGKAPAN INFORMASI
  // ==========================================

  Widget _buildCompleteness(List<InfoTopik> topics) {
    final total = topics.length;

    final filled = topics.where((item) => item.isFilled).length;

    final progress = total == 0 ? 0.0 : filled / total;

    final complete = total > 0 && filled == total;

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
                    'Kelengkapan informasi',

                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),

                Icon(
                  complete ? Icons.check_circle_outline : Icons.info_outline,

                  color: primaryColor,
                  size: 20,
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              '$filled dari $total',

              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),

            const SizedBox(height: 10),

            ClipRRect(
              borderRadius: BorderRadius.circular(8),

              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                color: primaryColor,

                backgroundColor: const Color(0xFFE5F4F1),
              ),
            ),

            const SizedBox(height: 10),

            Text(
              total == 0
                  ? 'Belum ada topik informasi.'
                  : complete
                  ? 'Seluruh topik informasi telah terisi.'
                  : '${total - filled} topik belum terisi.',

              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STATUS INFORMASI
  // ==========================================

  Widget _statusBadge(bool filled) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

      decoration: BoxDecoration(
        color: filled ? const Color(0xFFE5F4F1) : const Color(0xFFFFF1DF),

        borderRadius: BorderRadius.circular(6),
      ),

      child: Text(
        filled ? 'Terisi' : 'Belum terisi',

        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,

          color: filled ? primaryColor : Colors.orange.shade800,
        ),
      ),
    );
  }

  // ==========================================
  // KARTU INFORMASI
  // ==========================================

  Widget _buildTopicCard(InfoTopik item) {
    final title = _topicTitle(item);

    return _card(
      Padding(
        padding: const EdgeInsets.all(14),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            // HEADER KARTU
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,

              children: [
                Container(
                  width: 42,
                  height: 42,

                  decoration: BoxDecoration(
                    color: const Color(0xFFE5F4F1),
                    borderRadius: BorderRadius.circular(9),
                  ),

                  child: Icon(_topicIcon(item), color: primaryColor, size: 21),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        title,

                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 5),

                      _statusBadge(item.isFilled),
                    ],
                  ),
                ),

                // TOMBOL UBAH
                OutlinedButton(
                  onPressed: _busy || _errorMessage != null
                      ? null
                      : () => _editTopic(item),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryColor,

                    visualDensity: VisualDensity.compact,

                    side: BorderSide(color: Colors.grey.shade300),

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),

                  child: const Text('Ubah', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),

            const Divider(height: 24),

            // ISI INFORMASI
            Text(
              item.isFilled ? item.content : 'Informasi belum tersedia.',

              maxLines: 4,
              overflow: TextOverflow.ellipsis,

              style: TextStyle(
                fontSize: 13,
                height: 1.5,

                color: item.isFilled
                    ? const Color(0xFF344054)
                    : Colors.grey.shade600,
              ),
            ),

            if (item.isFilled)
              Align(
                alignment: Alignment.centerLeft,

                child: TextButton(
                  onPressed: () => _showDetail(item),

                  style: TextButton.styleFrom(
                    foregroundColor: primaryColor,
                    padding: EdgeInsets.zero,
                  ),

                  child: const Text(
                    'Lihat selengkapnya',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DETAIL INFORMASI
  // ==========================================

  Future<void> _showDetail(InfoTopik item) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: Text(_topicTitle(item)),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: SelectableText(
                item.content,

                style: const TextStyle(fontSize: 13, height: 1.5),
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
  // FORM UBAH INFORMASI
  // ==========================================

  Future<void> _editTopic(InfoTopik item) async {
    if (!mounted || _busy) return;

    setState(() {
      _editing = true;
    });

    String content = item.content;

    final title = _topicTitle(item);

    try {
      final result = await showDialog<String>(
        context: context,

        builder: (ctx) {
          return AlertDialog(
            title: Text(
              'Ubah $title',

              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),

            content: SizedBox(
              width: double.maxFinite,

              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Informasi ini digunakan sebagai '
                      'sumber jawaban asisten AI.',

                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 14),

                    TextFormField(
                      initialValue: content,

                      keyboardType: TextInputType.multiline,

                      minLines: 5,
                      maxLines: 10,

                      style: const TextStyle(fontSize: 13, height: 1.5),

                      decoration: InputDecoration(
                        labelText: title,

                        hintText: 'Masukkan informasi perusahaan',

                        alignLabelWithHint: true,

                        filled: true,
                        fillColor: const Color(0xFFF8FAF9),

                        contentPadding: const EdgeInsets.all(12),

                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),

                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),

                          borderSide: const BorderSide(color: primaryColor),
                        ),
                      ),

                      onChanged: (value) {
                        content = value;
                      },
                    ),

                    const SizedBox(height: 14),

                    Container(
                      width: double.infinity,

                      padding: const EdgeInsets.all(12),

                      decoration: BoxDecoration(
                        color: const Color(0xFFE5F4F1),

                        borderRadius: BorderRadius.circular(8),
                      ),

                      child: const Text(
                        'Pastikan informasi yang dimasukkan '
                        'benar dan sesuai dengan informasi '
                        'resmi perusahaan.',

                        style: TextStyle(
                          fontSize: 11,
                          color: primaryColor,
                          height: 1.5,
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

                child: const Text('Batal'),
              ),

              _primaryButton('Simpan', () {
                Navigator.pop(ctx, content);
              }),
            ],
          );
        },
      );

      if (!mounted || result == null) {
        return;
      }

      // TIDAK MENGIRIM REQUEST JIKA
      // INFORMASI TIDAK BERUBAH
      if (result == item.content) {
        _notify('Tidak ada perubahan informasi.');
        return;
      }

      // KONFIRMASI JIKA TOPIK DIKOSONGKAN
      if (result.trim().isEmpty) {
        final confirmed = await showDialog<bool>(
          context: context,

          builder: (ctx) {
            return AlertDialog(
              title: const Text('Kosongkan informasi?'),

              content: Text(
                'Informasi $title akan dikosongkan. '
                'Hal ini dapat memengaruhi jawaban '
                'asisten AI kepada pelanggan.',
              ),

              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),

                  child: const Text('Batal'),
                ),

                _primaryButton('Lanjutkan', () => Navigator.pop(ctx, true)),
              ],
            );
          },
        );

        if (!mounted || confirmed != true) {
          return;
        }
      }

      // ======================================
      // PERIKSA DATA TERBARU SEBELUM MENYIMPAN
      // ======================================

      final latest = await InfoPerusahaanService.fetchInfo();

      if (!mounted) return;

      final matching = latest
          .where((topic) => topic.topic == item.topic)
          .toList();

      // MENCEGAH PENIMPaan DATA YANG SUDAH
      // DIUBAH DARI WEBSITE ATAU PENGGUNA LAIN
      if (matching.isEmpty || matching.first.content != item.content) {
        setState(() {
          _topics = latest;
          _errorMessage = null;
        });

        _notify(
          'Informasi telah berubah di server. '
          'Buka kembali topik sebelum mengedit.',
          isError: true,
        );

        return;
      }

      // ======================================
      // SIMPAN KE BACKEND
      // ======================================

      final newContent = result.trim().isEmpty ? '' : result;

      await InfoPerusahaanService.updateInfo(
        topic: item.topic,
        content: newContent,
      );

      if (!mounted) return;

      // ======================================
      // VERIFIKASI DATA SETELAH PENYIMPANAN
      // ======================================

      final updated = await InfoPerusahaanService.fetchInfo();

      if (!mounted) return;

      setState(() {
        _topics = updated;
        _errorMessage = null;
      });

      final verified = updated.any(
        (topic) => topic.topic == item.topic && topic.content == newContent,
      );

      if (verified) {
        _notify('Informasi $title berhasil disimpan.');
      } else {
        _notify(
          'Permintaan telah diproses, tetapi isi '
          'terbaru belum sesuai. Periksa kembali.',
          isError: true,
        );
      }
    } catch (error) {
      if (!mounted) return;

      final message = ConversationStore.describeError(error);

      setState(() {
        _errorMessage = message;
      });

      _notify(
        'Penyimpanan belum dapat dikonfirmasi: '
        '$message. Muat ulang data sebelum '
        'mencoba kembali.',

        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _editing = false;
        });
      }
    }
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  Widget _buildError() {
    return Container(
      width: double.infinity,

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
                  'Terjadi kendala',

                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            _errorMessage ?? '',

            style: const TextStyle(fontSize: 12, color: Colors.red),
          ),

          if (_topics != null)
            const Padding(
              padding: EdgeInsets.only(top: 8),

              child: Text(
                'Menampilkan data terakhir '
                'yang berhasil dimuat.',

                style: TextStyle(fontSize: 11),
              ),
            ),

          TextButton(
            onPressed: _busy ? null : loadInfo,

            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
