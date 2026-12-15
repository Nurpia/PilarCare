import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/chat_service.dart';
import 'conversation_store.dart';

class PatientDetailPage extends StatefulWidget {
  final String conversationId;

  const PatientDetailPage({super.key, required this.conversationId});

  @override
  State<PatientDetailPage> createState() => _PatientDetailPageState();
}

class _PatientDetailPageState extends State<PatientDetailPage> {
  // =============================================
  // DATA DARI BACKEND
  // =============================================

  bool _isLoading = true;
  bool _isProcessing = false;

  String? _errorMessage;

  int? _currentUserId;
  int? _assignedUserId;

  String patientName = '-';
  String patientPhone = '-';

  String conversationStage = '-';
  String conversationLabel = '-';

  String summary = 'Belum ada ringkasan.';

  String summaryTime = '';

  bool get _isAssigned => _assignedUserId != null;

  bool get _isAssignedToMe =>
      _currentUserId != null && _assignedUserId == _currentUserId;

  String get _assignedText {
    if (!_isAssigned) {
      return 'Belum ditugaskan';
    }

    if (_isAssignedToMe) {
      return 'Saya';
    }

    if (_currentUserId == null) {
      return 'Ditugaskan';
    }

    return 'Petugas lain';
  }

  String get _conversationPath =>
      '/api/v1/conversations/'
      '${Uri.encodeComponent(widget.conversationId)}';

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  // =============================================
  // FORMAT DATA
  // =============================================

  String _displayValue(dynamic value) {
    final text = (value ?? '').toString().trim();

    if (text.isEmpty || text.toLowerCase() == 'null') {
      return '-';
    }

    return text;
  }

  int? _asInt(dynamic value) {
    return int.tryParse(value?.toString() ?? '');
  }

  String _mapLabel(dynamic value) {
    final label = (value ?? '').toString().trim();

    switch (label.toLowerCase()) {
      case 'user_request':
        return 'Minta petugas';

      case '':
        return '-';

      default:
        return label;
    }
  }

  String _formatTime(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString())?.toLocal();

    if (date == null) return '';

    final hour = date.hour.toString().padLeft(2, '0');

    final minute = date.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  // =============================================
  // MENGAMBIL ID PENGGUNA LOGIN
  // =============================================

  Future<int?> _fetchCurrentUserId() async {
    final data = await ApiService.get('/api/v1/auth/me');

    if (data is Map) {
      final user = data['user'];

      return _asInt(
        data['id'] ?? data['user_id'] ?? (user is Map ? user['id'] : null),
      );
    }

    return null;
  }

  // =============================================
  // MENGAMBIL DETAIL PERCAKAPAN
  // =============================================

  Future<void> _fetchDetail() async {
    final data = await ChatService.fetchConversation(widget.conversationId);

    final patient = data['patient'];

    String name;
    String phone;

    // Mengambil nama dan telepon dari data pasien.
    // Tidak menggunakan wa_contact untuk telepon pasien.

    if (patient is Map) {
      name = _displayValue(
        patient['name'] ?? patient['full_name'] ?? data['patient_name'],
      );

      phone = _displayValue(
        patient['phone'] ?? patient['phone_number'] ?? patient['telephone'],
      );
    } else {
      name = _displayValue(data['patient_name']);

      phone = '-';
    }

    final rawSummary = (data['ai_summary'] ?? '').toString().trim();

    int? userId = _currentUserId;

    if (userId == null) {
      try {
        userId = await _fetchCurrentUserId();
      } catch (e) {
        debugPrint(
          'Identitas pengguna belum terbaca: '
          '${e.runtimeType}',
        );
      }
    }

    if (!mounted) return;

    setState(() {
      patientName = name;
      patientPhone = phone;

      conversationStage = _displayValue(data['stage']);

      conversationLabel = _mapLabel(data['label']);

      _assignedUserId = _asInt(data['assigned_user_id']);

      _currentUserId = userId;

      summary = rawSummary.isEmpty ? 'Belum ada ringkasan.' : rawSummary;

      // Tidak memakai jam dummy.
      // Kosong jika backend tidak menyediakan waktunya.
      summaryTime = _formatTime(data['ai_summary_updated_at']);

      _errorMessage = null;
    });
  }

  Future<void> _loadDetail() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _fetchDetail();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = ConversationStore.describeError(e);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // =============================================
  // MENAMPILKAN NOTIFIKASI
  // =============================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // =============================================
  // MENJALANKAN TINDAKAN KE BACKEND
  // =============================================

  Future<void> _performAction({
    required Future<void> Function() action,
    required String successMessage,
    bool refreshConversation = false,
  }) async {
    if (_isProcessing || _isLoading) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    bool actionSucceeded = false;

    try {
      await action();

      actionSucceeded = true;

      // Mengambil ulang data asli dari backend.
      await _fetchDetail();

      if (refreshConversation) {
        final store = ConversationStore.instance;

        if (store.findById(widget.conversationId) != null) {
          await store.fetchConversationMessages(widget.conversationId);
        }
      }

      _showMessage(successMessage);
    } catch (e) {
      final message = ConversationStore.describeError(e);

      if (actionSucceeded) {
        if (mounted) {
          setState(() {
            _errorMessage = message;
          });
        }

        _showMessage(
          'Tindakan berhasil, tetapi data terbaru '
          'belum dapat dimuat. Silakan refresh.',
        );
      } else {
        _showMessage(message);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  // =============================================
  // BUAT ULANG RINGKASAN AI
  // =============================================

  Future<void> _regenerateSummary() async {
    await _performAction(
      action: () async {
        await ApiService.post(
          '$_conversationPath/summarize',
          <String, dynamic>{},
        );
      },
      successMessage: 'Permintaan pembuatan ringkasan berhasil',
    );
  }

  // =============================================
  // TUGASKAN KEPADA SAYA
  // =============================================

  Future<void> _assignToMe() async {
    await _performAction(
      action: () async {
        final userId = _currentUserId ?? await _fetchCurrentUserId();

        if (userId == null) {
          throw StateError('ID pengguna login belum ditemukan.');
        }

        await ApiService.post('$_conversationPath/assign', {'user_id': userId});

        if (mounted) {
          setState(() {
            _currentUserId = userId;
          });
        }
      },
      successMessage: 'Percakapan ditugaskan kepada Anda',
      refreshConversation: true,
    );
  }

  // =============================================
  // LEPAS TUGAS
  // =============================================

  Future<void> _releaseTask() async {
    await _performAction(
      action: () async {
        await ApiService.post(
          '$_conversationPath/release',
          <String, dynamic>{},
        );
      },
      successMessage: 'Permintaan pelepasan tugas berhasil',
      refreshConversation: true,
    );
  }

  // =============================================
  // DESAIN SECTION CARD ASLI
  // =============================================

  Widget _sectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE0E4E8)),
      ),
      child: child,
    );
  }

  // =============================================
  // DESAIN SECTION TITLE ASLI
  // =============================================

  Widget _sectionTitle({required IconData icon, required String title}) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF009688), size: 18),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFF263238),
          ),
        ),
      ],
    );
  }

  // =============================================
  // DESAIN DETAIL ROW ASLI
  // =============================================

  Widget _detailRow({required String label, required Widget value}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF758092)),
            ),
          ),
          Expanded(child: value),
        ],
      ),
    );
  }

  Widget _plainValue(String value) {
    return Text(
      value,
      style: const TextStyle(fontSize: 12, color: Color(0xFF263238)),
    );
  }

  // =============================================
  // DESAIN STATUS BADGE ASLI
  // =============================================

  Widget _statusBadge({
    required String text,
    required Color backgroundColor,
    required Color textColor,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              color: textColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // =============================================
  // TAMPILAN ASLI
  // =============================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF263238)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Detail Pasien & Ringkasan AI',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xFF263238),
          ),
        ),
      ),

      body: RefreshIndicator(
        color: const Color(0xFF009688),
        onRefresh: _loadDetail,

        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),

          padding: const EdgeInsets.all(16),

          child: Column(
            children: [
              // =================================
              // DATA PASIEN
              // =================================

              _sectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    _sectionTitle(
                      icon: Icons.person_outline,
                      title: 'Data Pasien',
                    ),

                    _detailRow(label: 'Nama', value: _plainValue(patientName)),

                    _detailRow(
                      label: 'Telepon',
                      value: _plainValue(patientPhone),
                    ),
                  ],
                ),
              ),

              // =================================
              // DATA PERCAKAPAN
              // =================================
              _sectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    _sectionTitle(
                      icon: Icons.chat_bubble_outline,
                      title: 'Data Percakapan',
                    ),

                    _detailRow(
                      label: 'Tahap',
                      value: _plainValue(conversationStage),
                    ),

                    _detailRow(
                      label: 'Label',
                      value: _statusBadge(
                        text: conversationLabel,
                        backgroundColor: const Color(0xFFFFEBEE),
                        textColor: Colors.red,
                      ),
                    ),

                    _detailRow(
                      label: 'Ditugaskan',
                      value: _statusBadge(
                        text: _assignedText,

                        backgroundColor: _isAssigned
                            ? const Color(0xFFE7F5EF)
                            : const Color(0xFFF0F0F0),

                        textColor: _isAssigned
                            ? const Color(0xFF087F66)
                            : Colors.grey,

                        icon: _isAssigned ? Icons.headset_mic_outlined : null,
                      ),
                    ),
                  ],
                ),
              ),

              // =================================
              // RINGKASAN AI
              // =================================
              _sectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Row(
                      children: [
                        _sectionTitle(
                          icon: Icons.auto_awesome_outlined,
                          title: 'Ringkasan AI',
                        ),

                        const Spacer(),

                        Text(
                          summaryTime,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    Text(
                      _isLoading
                          ? 'Memuat ringkasan...'
                          : _errorMessage != null
                          ? _errorMessage!
                          : summary,

                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: Color(0xFF263238),
                      ),
                    ),

                    const SizedBox(height: 14),

                    Container(
                      width: double.infinity,

                      padding: const EdgeInsets.all(10),

                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F8FA),
                        borderRadius: BorderRadius.circular(10),
                      ),

                      child: Text(
                        patientName == '-'
                            ? 'Berdasarkan percakapan. '
                                  'Nama pasien belum tersedia.'
                            : 'Ringkasan berdasarkan '
                                  'riwayat percakapan.',

                        style: const TextStyle(
                          fontSize: 10,
                          height: 1.5,
                          color: Color(0xFF758092),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),

      // =========================================
      // TOMBOL PENGELOLAAN TUGAS
      // DESAIN DAN POSISI TETAP SEPERTI ASLI
      // =========================================
      bottomNavigationBar: SafeArea(
        top: false,

        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),

          decoration: const BoxDecoration(
            color: Colors.white,

            border: Border(top: BorderSide(color: Color(0xFFE0E4E8))),
          ),

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              // BUAT ULANG RINGKASAN

              SizedBox(
                width: double.infinity,
                height: 42,

                child: OutlinedButton(
                  onPressed:
                      _isLoading || _isProcessing || _errorMessage != null
                      ? null
                      : _regenerateSummary,

                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF263238),

                    side: const BorderSide(color: Color(0xFFE0E4E8)),

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),

                  child: const Text(
                    'Buat ulang ringkasan',

                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  // TUGASKAN KE SAYA

                  Expanded(
                    child: SizedBox(
                      height: 42,

                      child: ElevatedButton(
                        onPressed:
                            _isLoading ||
                                _isProcessing ||
                                _errorMessage != null ||
                                _isAssignedToMe
                            ? null
                            : _assignToMe,

                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE8ECEF),

                          foregroundColor: Colors.grey,

                          elevation: 0,

                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),

                        child: const Text(
                          'Tugaskan ke saya',

                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // LEPAS TUGAS
                  Expanded(
                    child: SizedBox(
                      height: 42,

                      child: OutlinedButton(
                        onPressed:
                            _isLoading ||
                                _isProcessing ||
                                _errorMessage != null ||
                                !_isAssignedToMe
                            ? null
                            : _releaseTask,

                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,

                          side: const BorderSide(color: Colors.red),

                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),

                        child: const Text(
                          'Lepas tugas',

                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
