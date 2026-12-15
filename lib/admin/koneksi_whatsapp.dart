import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/koneksi_whatsapp_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

enum _ChannelAction { reconnect, login, logout }

class KoneksiWhatsAppPage extends StatefulWidget {
  const KoneksiWhatsAppPage({super.key});

  @override
  State<KoneksiWhatsAppPage> createState() => _KoneksiWhatsAppPageState();
}

class _KoneksiWhatsAppPageState extends State<KoneksiWhatsAppPage> {
  Map<String, dynamic>? _channel;

  bool? _online;

  bool _loading = false;
  bool _processing = false;

  String? _errorMessage;

  Uint8List? _qrImage;

  Timer? _refreshTimer;

  DateTime? _lastChecked;

  // ==========================================
  // STATUS KONEKSI
  // ==========================================

  bool get _connected => _channel?['is_connected'] == true;

  bool get _loggedIn => _channel?['is_logged_in'] == true;

  bool get _busy => _loading || _processing;

  bool get _ready =>
      _channel != null && _online != null && _errorMessage == null;

  bool get _canReconnect =>
      _ready && !_busy && !_connected && _loggedIn && _online == false;

  bool get _canLogin =>
      _ready && !_busy && !_connected && !_loggedIn && _online == false;

  bool get _canLogout => _ready && !_busy && (_connected || _loggedIn);

  // ==========================================
  // INITIAL LOAD DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    loadChannel();

    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted ||
          _busy ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      final lastChecked = _lastChecked;

      // CEK LEBIH SERING KETIKA QR DITAMPILKAN
      final interval = _qrImage != null
          ? const Duration(seconds: 5)
          : const Duration(seconds: 30);

      if (lastChecked == null ||
          DateTime.now().difference(lastChecked) >= interval) {
        loadChannel();
      }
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

  String _connectionLabel() {
    final connected = _channel?['is_connected'];

    if (connected is! bool) return '—';

    return connected ? 'Aktif' : 'Terputus';
  }

  String _loginLabel() {
    final loggedIn = _channel?['is_logged_in'];

    if (loggedIn is! bool) return '—';

    return loggedIn ? 'Sudah' : 'Belum';
  }

  String _onlineLabel() {
    if (_online == null) return '—';

    return _online == true ? 'Online' : 'Offline';
  }

  String _statusTitle() {
    if (!_ready) {
      return 'Status belum terverifikasi';
    }

    if (_connected && _loggedIn && _online == true) {
      return 'Terhubung';
    }

    if (!_connected && _online == false) {
      return 'Terputus';
    }

    return 'Perlu diperiksa';
  }

  String _statusDescription() {
    if (!_ready) {
      return 'Perbarui status untuk memeriksa koneksi.';
    }

    if (_connected && _loggedIn && _online == true) {
      return 'Perangkat sudah login dan online.';
    }

    if (!_connected && _loggedIn && _online == false) {
      return 'Perangkat masih tertaut. '
          'Gunakan Sambungkan ulang.';
    }

    if (!_connected && !_loggedIn && _online == false) {
      return 'Perangkat perlu ditautkan kembali '
          'melalui QR Code.';
    }

    return 'Status perangkat dan kanal belum sepenuhnya '
        'sesuai. Perbarui status kembali.';
  }

  Color _statusColor() {
    if (!_ready) {
      return Colors.grey.shade600;
    }

    if (_connected && _loggedIn && _online == true) {
      return primaryColor;
    }

    if (!_connected && _online == false) {
      return Colors.red.shade700;
    }

    return Colors.orange.shade800;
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
  // AMBIL STATUS DARI BACKEND
  // ==========================================

  Future<void> _fetchStatus() async {
    final results = await Future.wait<Map<String, dynamic>>([
      KoneksiWhatsAppService.fetchChannel(),

      KoneksiWhatsAppService.fetchChannelStatus(),
    ]);

    if (!mounted) return;

    final channel = results[0];
    final status = results[1];

    if (channel['is_connected'] is! bool ||
        channel['is_logged_in'] is! bool ||
        status['online'] is! bool) {
      throw const FormatException('Format status WhatsApp tidak sesuai.');
    }

    setState(() {
      _channel = channel;

      _online = status['online'] as bool;

      _lastChecked = DateTime.now();

      _errorMessage = null;

      // SEMBUNYIKAN QR JIKA PERANGKAT
      // SUDAH BERHASIL TERTAUT
      if (_connected || _loggedIn || _online == true) {
        _qrImage = null;
      }
    });
  }

  // ==========================================
  // PERBARUI STATUS
  // ==========================================

  Future<void> loadChannel({bool showNotification = false}) async {
    if (!mounted || _busy) return;

    setState(() {
      _loading = true;
    });

    try {
      await _fetchStatus();

      if (!mounted) return;

      if (showNotification) {
        _notify('Status WhatsApp telah diperbarui.');
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = ConversationStore.describeError(error);

        _lastChecked = DateTime.now();

        _qrImage = null;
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
  // DECODE GAMBAR QR DARI BACKEND
  // ==========================================

  Uint8List _decodeQr(Map<String, dynamic> response) {
    final images = <String>{};

    void findImage(dynamic value) {
      if (value is String) {
        if (value.startsWith('data:image/png;base64,') ||
            value.startsWith('data:image/jpeg;base64,') ||
            value.startsWith('data:image/webp;base64,')) {
          images.add(value);
        }
      } else if (value is Map) {
        for (final item in value.values) {
          findImage(item);
        }
      } else if (value is List) {
        for (final item in value) {
          findImage(item);
        }
      }
    }

    findImage(response);

    if (images.length != 1) {
      throw const FormatException(
        'Gambar QR tidak ditemukan atau '
        'format respons QR belum sesuai.',
      );
    }

    final image = images.first;

    final separator = image.indexOf(',');

    final bytes = base64Decode(image.substring(separator + 1));

    if (bytes.isEmpty) {
      throw const FormatException('Gambar QR kosong.');
    }

    return bytes;
  }

  // ==========================================
  // VALIDASI TINDAKAN
  // ==========================================

  bool _actionAllowed(_ChannelAction action) {
    if (!_ready) return false;

    switch (action) {
      case _ChannelAction.reconnect:
        return !_connected && _loggedIn && _online == false;

      case _ChannelAction.login:
        return !_connected && !_loggedIn && _online == false;

      case _ChannelAction.logout:
        return _connected || _loggedIn;
    }
  }

  // ==========================================
  // KONFIRMASI TINDAKAN
  // ==========================================

  Future<bool> _confirmAction(_ChannelAction action) async {
    if (!mounted) return false;

    String title;
    String message;
    String buttonLabel;

    switch (action) {
      case _ChannelAction.reconnect:
        title = 'Sambungkan ulang?';

        message =
            'Perangkat WhatsApp yang masih tertaut '
            'akan dicoba untuk disambungkan kembali.';

        buttonLabel = 'Sambungkan';

      case _ChannelAction.login:
        title = 'Login ulang WhatsApp?';

        message =
            'Sesi penautan perangkat akan dibuat '
            'melalui QR Code. Pastikan kamu memiliki '
            'akses ke WhatsApp utama perusahaan.';

        buttonLabel = 'Tampilkan QR';

      case _ChannelAction.logout:
        title = 'Putuskan perangkat?';

        message =
            'Perangkat WhatsApp perusahaan akan '
            'dilepas dari sistem PilarCare.\n\n'
            'Asisten tidak dapat membalas pelanggan '
            'melalui koneksi ini sampai perangkat '
            'ditautkan kembali.';

        buttonLabel = 'Putuskan';
    }

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: Text(title),

          content: SingleChildScrollView(
            child: Text(
              message,

              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),

              child: const Text('Batal'),
            ),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: action == _ChannelAction.logout
                    ? Colors.red.shade700
                    : primaryColor,

                foregroundColor: Colors.white,
              ),

              onPressed: () => Navigator.pop(ctx, true),

              child: Text(buttonLabel),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  // ==========================================
  // JALANKAN TINDAKAN KE BACKEND
  // ==========================================

  Future<void> _runAction(_ChannelAction action) async {
    if (!mounted || _busy || !_actionAllowed(action)) {
      return;
    }

    setState(() {
      _processing = true;
    });

    try {
      final confirmed = await _confirmAction(action);

      if (!mounted || !confirmed) return;

      // PERIKSA ULANG KONDISI SERVER
      // SEBELUM MENJALANKAN POST
      await _fetchStatus();

      if (!mounted) return;

      if (!_actionAllowed(action)) {
        _notify(
          'Status perangkat telah berubah. '
          'Tindakan dibatalkan.',
        );

        return;
      }

      switch (action) {
        // SAMBUNGKAN ULANG
        case _ChannelAction.reconnect:
          await KoneksiWhatsAppService.reconnect();

          if (!mounted) return;

          await _fetchStatus();

          if (!mounted) return;

          if (_connected && _loggedIn && _online == true) {
            _notify('WhatsApp berhasil disambungkan kembali.');
          } else {
            _notify(
              'Permintaan reconnect telah diproses. '
              'Periksa kembali status perangkat.',
            );
          }

        // LOGIN ULANG
        case _ChannelAction.login:
          setState(() {
            _qrImage = null;
          });

          final response = await KoneksiWhatsAppService.login();

          if (!mounted) return;

          await _fetchStatus();

          if (!mounted) return;

          if (_connected || _loggedIn || _online == true) {
            _notify(
              'Status perangkat telah berubah. '
              'Periksa informasi koneksi.',
            );

            return;
          }

          final qr = _decodeQr(response);

          setState(() {
            _qrImage = qr;
          });

        // PUTUSKAN PERANGKAT
        case _ChannelAction.logout:
          await KoneksiWhatsAppService.logout();

          if (!mounted) return;

          setState(() {
            _qrImage = null;
          });

          await _fetchStatus();

          if (!mounted) return;

          if (!_connected && !_loggedIn && _online == false) {
            _notify('Perangkat WhatsApp berhasil diputuskan.');
          } else {
            _notify(
              'Permintaan logout telah diproses. '
              'Status terbaru perlu diperiksa kembali.',
            );
          }
      }
    } catch (error) {
      if (!mounted) return;

      final message = ConversationStore.describeError(error);

      setState(() {
        _errorMessage = message;
        _qrImage = null;
      });

      _notify(
        'Tindakan belum dapat dikonfirmasi: '
        '$message. Perbarui status sebelum '
        'mencoba kembali.',

        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  // ==========================================
  // HELPER CARD
  // ==========================================

  Widget _card(Widget child) {
    return Card(
      color: Colors.white,
      elevation: 1,

      margin: const EdgeInsets.only(bottom: 14),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),

        side: BorderSide(color: Colors.grey.shade200),
      ),

      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }

  // ==========================================
  // HELPER BARIS INFORMASI
  // ==========================================

  Widget _buildInfoRow(String label, String value, {Color? color}) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),

          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Expanded(
                flex: 2,

                child: Text(
                  label,

                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                flex: 3,

                child: SelectableText(
                  value,

                  textAlign: TextAlign.right,

                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,

                    color: color ?? const Color(0xFF252525),
                  ),
                ),
              ),
            ],
          ),
        ),

        Divider(height: 1, color: Colors.grey.shade200),
      ],
    );
  }

  // ==========================================
  // TOMBOL TINDAKAN
  // ==========================================

  Widget _actionButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    bool filled = false,
    bool danger = false,
  }) {
    final color = danger ? Colors.red.shade700 : primaryColor;

    return SizedBox(
      width: double.infinity,

      child: filled
          ? ElevatedButton.icon(
              onPressed: onPressed,

              icon: Icon(icon, size: 18),

              label: Text(label, style: const TextStyle(fontSize: 12)),

              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,

                minimumSize: const Size(0, 44),

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            )
          : OutlinedButton.icon(
              onPressed: onPressed,

              icon: Icon(icon, size: 18),

              label: Text(label, style: const TextStyle(fontSize: 12)),

              style: OutlinedButton.styleFrom(
                foregroundColor: color,

                minimumSize: const Size(0, 44),

                side: BorderSide(color: Colors.grey.shade300),

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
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
        if (_busy)
          const LinearProgressIndicator(color: primaryColor, minHeight: 2),

        Expanded(
          child: RefreshIndicator(
            color: primaryColor,

            onRefresh: () => loadChannel(),

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              children: [
                Text(
                  'Kelola koneksi perangkat WhatsApp '
                  '(GOWA) yang digunakan asisten '
                  'PilarCare untuk melayani pelanggan.',

                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: Colors.grey.shade600,
                  ),
                ),

                const SizedBox(height: 16),

                if (_errorMessage != null) _buildError(),

                if (_channel == null && _loading)
                  const Padding(
                    padding: EdgeInsets.all(30),

                    child: Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    ),
                  )
                else
                  _buildConnectionCard(),

                if (_qrImage != null) _buildQrCard(),

                _buildGuideCard(),

                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // CARD KONEKSI WHATSAPP
  // ==========================================

  Widget _buildConnectionCard() {
    final statusColor = _statusColor();

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          // HEADER STATUS
          Column(
            children: [
              Container(
                width: 68,
                height: 68,

                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.10),

                  shape: BoxShape.circle,
                ),

                child: Icon(Icons.chat_outlined, color: statusColor, size: 33),
              ),

              const SizedBox(height: 12),

              const Text(
                'Perangkat WhatsApp',

                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),

                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.10),

                  borderRadius: BorderRadius.circular(20),
                ),

                child: Row(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Icon(
                      _ready && _connected && _loggedIn && _online == true
                          ? Icons.check_circle_outline
                          : Icons.info_outline,

                      color: statusColor,
                      size: 16,
                    ),

                    const SizedBox(width: 6),

                    Flexible(
                      child: Text(
                        _statusTitle(),

                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              Text(
                _statusDescription(),

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),

          const Divider(height: 30),

          // INFORMASI PERANGKAT
          _buildInfoRow('Perangkat', _text(_channel?['device_id'])),

          _buildInfoRow(
            'Koneksi',
            _connectionLabel(),

            color: _channel == null
                ? Colors.grey
                : _connected
                ? primaryColor
                : Colors.red.shade700,
          ),

          _buildInfoRow('Login', _loginLabel()),

          _buildInfoRow('Nomor (JID)', _text(_channel?['jid'])),

          _buildInfoRow(
            'Status kanal',
            _onlineLabel(),

            color: _online == null
                ? Colors.grey
                : _online == true
                ? primaryColor
                : Colors.red.shade700,
          ),

          const SizedBox(height: 16),

          // PERBARUI STATUS
          _actionButton(
            label: 'Perbarui status',

            icon: Icons.refresh,

            onPressed: _busy ? null : () => loadChannel(showNotification: true),
          ),

          const SizedBox(height: 6),

          // SAMBUNGKAN ULANG
          _actionButton(
            label: 'Sambungkan ulang',

            icon: Icons.link,

            onPressed: _canReconnect
                ? () => _runAction(_ChannelAction.reconnect)
                : null,
          ),

          const SizedBox(height: 6),

          // LOGIN ULANG
          _actionButton(
            label: 'Login ulang (QR)',

            icon: Icons.qr_code_2,

            filled: true,

            onPressed: _canLogin
                ? () => _runAction(_ChannelAction.login)
                : null,
          ),

          const SizedBox(height: 6),

          // PUTUSKAN PERANGKAT
          _actionButton(
            label: 'Putuskan perangkat',

            icon: Icons.link_off,

            danger: true,

            onPressed: _canLogout
                ? () => _runAction(_ChannelAction.logout)
                : null,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CARD QR CODE
  // ==========================================

  Widget _buildQrCard() {
    final qr = _qrImage;

    if (qr == null) {
      return const SizedBox.shrink();
    }

    return _card(
      Column(
        children: [
          const Text(
            'Pindai QR Code WhatsApp',

            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(12),

            decoration: BoxDecoration(
              color: Colors.white,

              border: Border.all(color: Colors.grey.shade300),

              borderRadius: BorderRadius.circular(10),
            ),

            child: Image.memory(
              qr,

              width: 220,
              height: 220,

              fit: BoxFit.contain,

              errorBuilder: (context, error, stackTrace) {
                return const Text(
                  'Gambar QR tidak dapat ditampilkan.',
                  textAlign: TextAlign.center,
                );
              },
            ),
          ),

          const SizedBox(height: 14),

          Text(
            'Buka WhatsApp pada perangkat utama, '
            'pilih Perangkat tertaut, kemudian '
            'Tautkan perangkat dan pindai QR ini.',

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: Colors.grey.shade600,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'QR berlaku dalam waktu singkat. '
            'Perbarui QR jika sudah kedaluwarsa.',

            textAlign: TextAlign.center,

            style: TextStyle(fontSize: 11, color: Colors.orange),
          ),

          const SizedBox(height: 14),

          _actionButton(
            label: 'Perbarui QR',

            icon: Icons.refresh,

            onPressed: _canLogin
                ? () => _runAction(_ChannelAction.login)
                : null,
          ),

          TextButton(
            onPressed: _busy
                ? null
                : () {
                    setState(() {
                      _qrImage = null;
                    });
                  },

            child: const Text('Tutup QR'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PANDUAN KONEKSI
  // ==========================================

  Widget _buildGuideCard() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Icon(Icons.info_outline, color: primaryColor, size: 20),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  'Panduan koneksi',

                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          _guideItem(
            Icons.refresh,
            'Perbarui status',
            'Memeriksa kondisi terbaru perangkat '
                'dari server PilarCare.',
          ),

          const Divider(height: 22),

          _guideItem(
            Icons.link,
            'Sambungkan ulang',
            'Digunakan apabila perangkat masih '
                'tertaut tetapi koneksi terputus.',
          ),

          const Divider(height: 22),

          _guideItem(
            Icons.qr_code_2,
            'Login ulang',
            'Digunakan apabila perangkat perlu '
                'ditautkan kembali melalui QR Code.',
          ),

          const Divider(height: 22),

          _guideItem(
            Icons.link_off,
            'Putuskan perangkat',
            'Melepas tautan perangkat WhatsApp '
                'dari sistem PilarCare.',
          ),
        ],
      ),
    );
  }

  Widget _guideItem(IconData icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Container(
          width: 35,
          height: 35,

          decoration: BoxDecoration(
            color: const Color(0xFFE5F4F1),

            borderRadius: BorderRadius.circular(8),
          ),

          child: Icon(icon, color: primaryColor, size: 19),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                title,

                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                description,

                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  Widget _buildError() {
    return Container(
      width: double.infinity,

      margin: const EdgeInsets.only(bottom: 14),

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
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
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

          if (_channel != null)
            const Padding(
              padding: EdgeInsets.only(top: 8),

              child: Text(
                'Informasi yang ditampilkan merupakan '
                'data terakhir dan belum terverifikasi '
                'sebagai kondisi terbaru.',

                style: TextStyle(fontSize: 11),
              ),
            ),

          TextButton(
            onPressed: _busy ? null : () => loadChannel(),

            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
