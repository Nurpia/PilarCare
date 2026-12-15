import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../services/dashboard_service.dart';
import 'inbox_page.dart' show InboxPlusLogoPainter;
import 'conversation_store.dart';

// ==================================================
// DASHBOARD LAPORAN & ANALITIK PILARCARE
// ==================================================

class DashboardPage extends StatefulWidget {
  final VoidCallback? onBackToInbox;

  const DashboardPage({super.key, this.onBackToInbox});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  // ==================================================
  // WARNA DESAIN ASLI
  // ==================================================

  static const Color primary = Color(0xFF078F78);
  static const Color orange = Color(0xFFF26A18);
  static const Color background = Color(0xFFF4F6F8);
  static const Color textColor = Color(0xFF172033);
  static const Color muted = Color(0xFF9AA6B5);

  static const Color borderColor = Color(0xFFE8EDF1);
  static const Color trackColor = Color(0xFFEDF1F4);
  static const Color systemColor = Color(0xFF91A4BC);

  String selectedPeriod = '90 hari';

  bool isLoading = true;
  bool isDownloading = false;
  bool showCalculationGuide = false;

  String? errorMessage;

  Map<String, dynamic> dashboardData = {};

  final Set<String> expandedTables = {};

  DateTime startDate = DateTime.now().subtract(const Duration(days: 90));

  DateTime endDate = DateTime.now().subtract(const Duration(days: 1));

  int _requestId = 0;

  // ==================================================
  // INISIALISASI
  // ==================================================

  @override
  void initState() {
    super.initState();

    final today = todayJakarta;

    // Default sampai hari terakhir yang sudah selesai.
    endDate = DateTime(today.year, today.month, today.day - 1);

    startDate = DateTime(endDate.year, endDate.month, endDate.day - 89);

    loadDashboard();
  }

  DateTime get todayJakarta {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));

    return DateTime(now.year, now.month, now.day);
  }

  // ==================================================
  // FORMAT TANGGAL
  // ==================================================

  // Format khusus untuk dikirim ke API.
  String apiDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  // Format untuk ditampilkan pada input tanggal.
  String displayInputDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String displayDate(DateTime date) {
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

    return '${date.day} ${months[date.month - 1]}';
  }

  String shortDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    return date == null ? '—' : displayDate(date);
  }

  String fullDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return '—';

    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

    return '${days[date.weekday - 1]}, '
        '${displayDate(date)}';
  }

  String get periodText {
    final from = dashboardData['start'] ?? apiDate(startDate);

    final to = dashboardData['end'] ?? apiDate(endDate);

    return '${fullDate(from)} – ${fullDate(to)}';
  }

  int get selectedDays {
    return DateTime.utc(endDate.year, endDate.month, endDate.day)
            .difference(
              DateTime.utc(startDate.year, startDate.month, startDate.day),
            )
            .inDays +
        1;
  }

  String get tenantName {
    return (dashboardData['tenant_name'] ?? 'PT Pilar Inovasi Informatika')
        .toString();
  }

  String get timezone {
    return (dashboardData['timezone'] ?? 'Asia/Jakarta').toString();
  }

  String get assistantName {
    final vertical = dashboardData['vertical']?.toString();

    switch (vertical) {
      case 'sales':
        return 'Asisten penjualan';

      case 'healthcare':
        return 'Asisten kesehatan';

      default:
        return vertical == null ? 'Asisten penjualan' : 'Asisten';
    }
  }

  // ==================================================
  // MENGAMBIL DATA BACKEND
  // ==================================================

  Future<void> loadDashboard() async {
    if (!mounted) return;

    final requestId = ++_requestId;

    final from = apiDate(startDate);
    final to = apiDate(endDate);

    setState(() {
      isLoading = true;
      errorMessage = null;
      dashboardData = {};
    });

    try {
      final data = await AnalyticsDashboardService.getOverview(
        from: from,
        to: to,
      );

      // Mencegah respons request lama menimpa
      // periode terbaru yang dipilih pengguna.
      if (!mounted || requestId != _requestId) {
        return;
      }

      const mapFields = [
        'totals',
        'leads',
        'first_response',
        'response_times',
        'closures',
      ];

      const listFields = ['daily', 'hours', 'funnel', 'handover_reasons', 'cs'];

      for (final field in mapFields) {
        if (data[field] is! Map) {
          throw FormatException('Format field $field tidak sesuai.');
        }
      }

      for (final field in listFields) {
        if (!data.containsKey(field) ||
            (data[field] != null && data[field] is! List)) {
          throw FormatException('Format field $field tidak sesuai.');
        }
      }

      setState(() {
        dashboardData = data;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) {
        return;
      }

      setState(() {
        errorMessage = ConversationStore.describeError(e);
      });

      debugPrint('Gagal mengambil analitik: ${e.runtimeType}');
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ==================================================
  // HELPER JSON
  // ==================================================

  Map<String, dynamic> asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return {};
  }

  List<Map<String, dynamic>> asList(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  num? asNumber(dynamic value) {
    final result = value is num ? value : num.tryParse(value?.toString() ?? '');

    if (result == null || !result.isFinite) {
      return null;
    }

    return result;
  }

  double number(dynamic value) {
    return asNumber(value)?.toDouble() ?? 0.0;
  }

  String displayValue(dynamic value) {
    final text = (value ?? '').toString().trim();

    return text.isEmpty ? '—' : text;
  }

  // ==================================================
  // FORMAT ANGKA INDONESIA
  // ==================================================

  String thousands(String value) {
    return value.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );
  }

  String countText(dynamic value) {
    final result = asNumber(value);

    if (result == null) return '—';

    return thousands(result.toInt().toString());
  }

  String decimalText(num value) {
    final parts = value.toStringAsFixed(1).split('.');

    return '${thousands(parts[0])},${parts[1]}';
  }

  double ratio(dynamic value, dynamic total) {
    final numerator = asNumber(value);
    final denominator = asNumber(total);

    if (numerator == null || denominator == null || denominator <= 0) {
      return 0.0;
    }

    return (numerator / denominator).clamp(0.0, 1.0).toDouble();
  }

  String percentage(dynamic value, dynamic total) {
    if (asNumber(value) == null ||
        asNumber(total) == null ||
        number(total) <= 0) {
      return '—';
    }

    return '${(ratio(value, total) * 100).round()}%';
  }

  // ==================================================
  // FORMAT DURASI SESUAI WEBSITE
  // ==================================================

  String durationText(dynamic value) {
    final seconds = asNumber(value);

    if (seconds == null || seconds < 0) {
      return '—';
    }

    final rounded = seconds.round();

    if (rounded < 60) {
      return '$rounded dtk';
    }

    if (rounded < 3600) {
      final minutes = rounded ~/ 60;
      final remaining = rounded % 60;

      if (remaining == 0) {
        return '$minutes mnt';
      }

      return '$minutes mnt $remaining dtk';
    }

    return '${decimalText(seconds / 3600)} jam';
  }

  String minutesText(dynamic value) {
    final minutes = asNumber(value);

    if (minutes == null || minutes < 0) {
      return '—';
    }

    return '${decimalText(minutes)} mnt';
  }

  double maximumCount(List<Map<String, dynamic>> items) {
    double maximum = 1.0;

    for (final item in items) {
      maximum = math.max(maximum, number(item['count']));
    }

    return maximum;
  }

  bool hasPositiveCount(List<Map<String, dynamic>> items) {
    return items.any((item) => number(item['count']) > 0);
  }

  // ==================================================
  // DATA ASLI BACKEND
  // ==================================================

  Map<String, dynamic> get totals => asMap(dashboardData['totals']);

  Map<String, dynamic> get leads => asMap(dashboardData['leads']);

  Map<String, dynamic> get firstResponse =>
      asMap(dashboardData['first_response']);

  Map<String, dynamic> get responseTimes =>
      asMap(dashboardData['response_times']);

  Map<String, dynamic> get closures => asMap(dashboardData['closures']);

  Map<String, dynamic> get aiResponse => asMap(responseTimes['ai']);

  Map<String, dynamic> get staffResponse => asMap(responseTimes['staff']);

  List<Map<String, dynamic>> get daily => asList(dashboardData['daily']);

  List<Map<String, dynamic>> get handoverReasons =>
      asList(dashboardData['handover_reasons']);

  List<Map<String, dynamic>> get funnel => asList(dashboardData['funnel']);

  List<Map<String, dynamic>> get staff => asList(dashboardData['cs']);

  List<dynamic> get hours {
    final data = dashboardData['hours'];

    return data is List ? data : [];
  }

  dynamic get totalConversations => totals['new_conversations'];

  dynamic get totalHandover => totals['handed_over'];

  dynamic get totalAi => totals['ai_handled'];

  bool get hasConversations => number(totalConversations) > 0;

  double get handleRate {
    final rate = asNumber(totals['handle_rate']);

    if (!hasConversations) return 0.0;

    if (rate == null) {
      return ratio(totalAi, totalConversations);
    }

    return rate.clamp(0.0, 1.0).toDouble();
  }

  bool get hasDailyData {
    return daily.any(
      (item) => number(item['new']) > 0 || number(item['handed_over']) > 0,
    );
  }

  bool get hasHourData {
    return hours.any((item) => number(item) > 0);
  }

  double get totalReplies {
    return number(aiResponse['replies']) + number(staffResponse['replies']);
  }

  String get firstResponseStatus {
    final unanswered = asNumber(firstResponse['unanswered']);

    if (unanswered == null) return '—';

    if (unanswered == 0) {
      return 'Semua sudah dibalas';
    }

    return '${countText(unanswered)} '
        'percakapan belum dibalas';
  }

  // ==================================================
  // FILTER 7, 30, DAN 90 HARI
  // ==================================================

  void changePeriod(String period) {
    final days = int.tryParse(period.split(' ').first) ?? 90;

    setState(() {
      selectedPeriod = period;

      startDate = DateTime(
        endDate.year,
        endDate.month,
        endDate.day - (days - 1),
      );
    });

    loadDashboard();
  }

  Future<void> selectStartDate() async {
    final earliest = DateTime(2020);

    final selected = await showDatePicker(
      context: context,
      initialDate: startDate,
      firstDate: startDate.isBefore(earliest) ? startDate : earliest,
      lastDate: endDate,
    );

    if (selected == null || !mounted) return;

    setState(() {
      startDate = selected;

      final days = selectedDays;

      selectedPeriod = [7, 30, 90].contains(days) ? '$days hari' : 'custom';
    });

    loadDashboard();
  }

  Future<void> selectEndDate() async {
    final earliest = DateTime(2020);

    final selected = await showDatePicker(
      context: context,
      initialDate: endDate,
      firstDate: selectedPeriod == 'custom'
          ? startDate
          : endDate.isBefore(earliest)
          ? endDate
          : earliest,
      lastDate: todayJakarta,
    );

    if (selected == null || !mounted) return;

    final days = selectedDays;

    setState(() {
      endDate = selected;

      if (selectedPeriod != 'custom') {
        startDate = DateTime(
          selected.year,
          selected.month,
          selected.day - (days - 1),
        );
      } else {
        final newDays = selectedDays;

        selectedPeriod = [7, 30, 90].contains(newDays)
            ? '$newDays hari'
            : 'custom';
      }
    });

    loadDashboard();
  }

  // ==================================================
  // UNDUH CSV — TETAP DIPERTAHANKAN
  // ==================================================

  Future<void> downloadCsv() async {
    if (isDownloading || isLoading) return;

    final from = apiDate(startDate);
    final to = apiDate(endDate);

    setState(() {
      isDownloading = true;
    });

    try {
      final csv = await AnalyticsDashboardService.exportCsv(from: from, to: to);

      if (!mounted) return;

      final bytes = Uint8List.fromList(utf8.encode(csv));

      final result = await FilePicker.saveFile(
        dialogTitle: 'Simpan laporan PilarCare',
        fileName: 'laporan_${from}_$to.csv',
        bytes: bytes,
      );

      if (!mounted) return;

      if (result != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Laporan CSV berhasil disimpan.')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ConversationStore.describeError(e))),
      );
    } finally {
      if (mounted) {
        setState(() {
          isDownloading = false;
        });
      }
    }
  }

  // ==================================================
  // HEADER LOGO SAMA DENGAN INBOX
  // ==================================================

  Widget header() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: Row(
        children: [
          SizedBox(
            width: 27,
            height: 27,
            child: CustomPaint(
              painter: InboxPlusLogoPainter(color: const Color(0xFF0C927C)),
            ),
          ),

          const SizedBox(width: 6),

          const Text(
            'PilarCare',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0C927C),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // KARTU STATISTIK — DESAIN ASLI
  // ==================================================

  Widget statCard(String title, String value, String description) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 10, color: muted)),

          const SizedBox(height: 6),

          Text(
            value,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),

          const SizedBox(height: 4),

          Text(description, style: const TextStyle(fontSize: 9, color: muted)),
        ],
      ),
    );
  }

  // ==================================================
  // SECTION CARD — DESAIN ASLI
  // ==================================================

  Widget sectionCard({
    required String title,
    String? subtitle,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),

          if (subtitle != null) ...[
            const SizedBox(height: 4),

            Text(
              subtitle,
              style: const TextStyle(fontSize: 9, color: muted, height: 1.4),
            ),
          ],

          const SizedBox(height: 12),

          child,
        ],
      ),
    );
  }

  // ==================================================
  // INPUT TANGGAL
  // ==================================================

  Widget dateField(String label, DateTime date, VoidCallback onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: muted)),

        const SizedBox(height: 5),

        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE6EBEF)),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    displayInputDate(date),
                    style: const TextStyle(fontSize: 11, color: textColor),
                  ),
                ),

                const Icon(
                  Icons.calendar_today_outlined,
                  size: 13,
                  color: textColor,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // FILTER TANGGAL & CSV
  // ==================================================

  Widget dateFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ['7 hari', '30 hari', '90 hari'].map((period) {
            final selected = selectedPeriod == period;

            return GestureDetector(
              onTap: () => changePeriod(period),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: selected ? primary : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? primary : const Color(0xFFE6EBEF),
                  ),
                ),
                child: Text(
                  period,
                  style: TextStyle(
                    fontSize: 9,
                    color: selected ? Colors.white : textColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(child: dateField('Dari', startDate, selectStartDate)),

            const SizedBox(width: 7),

            Expanded(child: dateField('Sampai', endDate, selectEndDate)),
          ],
        ),

        const SizedBox(height: 7),

        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: isLoading || isDownloading ? null : downloadCsv,

            icon: const Icon(Icons.download, size: 13),

            label: Text(
              isDownloading ? 'Mengunduh...' : 'Unduh CSV',
              style: const TextStyle(fontSize: 9),
            ),

            style: OutlinedButton.styleFrom(
              foregroundColor: primary,
              side: const BorderSide(color: primary),
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // PERSENTASE PENANGANAN AI
  // ==================================================

  Widget aiHandlingCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFE7F5F1),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFD8EEE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ditangani AI tanpa petugas',
            style: TextStyle(fontSize: 10, color: muted),
          ),

          const SizedBox(height: 3),

          Text(
            hasConversations ? '${(handleRate * 100).round()}%' : '—',
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),

          const SizedBox(height: 7),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: handleRate,
              minHeight: 6,
              backgroundColor: Colors.white,
              valueColor: const AlwaysStoppedAnimation<Color>(primary),
            ),
          ),

          const SizedBox(height: 7),

          Text(
            hasConversations
                ? '${countText(totalAi)} dari '
                      '${countText(totalConversations)} '
                      'percakapan selesai tanpa petugas'
                : 'Belum ada percakapan pada rentang ini',
            style: const TextStyle(fontSize: 9, color: muted),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // LEGENDA GRAFIK
  // ==================================================

  Widget legend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),

        const SizedBox(width: 4),

        Text(label, style: const TextStyle(fontSize: 9, color: muted)),
      ],
    );
  }

  // ==================================================
  // DATA KOSONG
  // ==================================================

  Widget leadEmpty({String message = 'Belum ada data pada rentang ini.'}) {
    return SizedBox(
      width: double.infinity,
      height: 95,
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, color: muted),
        ),
      ),
    );
  }

  // ==================================================
  // TABEL DINAMIS
  // ==================================================

  Widget dataTable(List<String> headers, List<List<String>> rows) {
    if (rows.isEmpty) {
      return leadEmpty();
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: List.generate(
              headers.length,
              (index) => Expanded(
                flex: index == 0 ? 4 : 2,
                child: Text(
                  headers[index],
                  textAlign: index == 0 ? TextAlign.left : TextAlign.center,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
            ),
          ),
        ),

        const Divider(height: 1, color: borderColor),

        for (final row in rows) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: List.generate(
                headers.length,
                (index) => Expanded(
                  flex: index == 0 ? 4 : 2,
                  child: Text(
                    index < row.length ? row[index] : '—',
                    textAlign: index == 0 ? TextAlign.left : TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: textColor),
                  ),
                ),
              ),
            ),
          ),

          const Divider(height: 1, color: trackColor),
        ],
      ],
    );
  }

  // ==================================================
  // LIHAT SEBAGAI TABEL
  // ==================================================

  Widget expandableTable({
    required String id,
    required Widget child,
    String label = 'Lihat sebagai tabel',
  }) {
    final expanded = expandedTables.contains(id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),

        InkWell(
          onTap: () {
            setState(() {
              if (expanded) {
                expandedTables.remove(id);
              } else {
                expandedTables.add(id);
              }
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Icon(
                  expanded ? Icons.arrow_drop_down : Icons.arrow_right,
                  size: 18,
                  color: const Color(0xFF8195A8),
                ),

                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 9,
                      color: Color(0xFF8195A8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (expanded) ...[const SizedBox(height: 5), child],
      ],
    );
  }

  // ==================================================
  // SKALA GRAFIK VERTIKAL
  // ==================================================

  double chartMaximum(double value) {
    if (value <= 1) return 1.0;

    double magnitude = 1.0;

    while (value > 10 * magnitude) {
      magnitude *= 10;
    }

    for (final step in [1, 2, 5, 10]) {
      final candidate = step * magnitude;

      if (candidate >= value) {
        return candidate;
      }
    }

    return value;
  }

  String axisNumber(double value) {
    if (value == value.roundToDouble()) {
      return countText(value);
    }

    return decimalText(value);
  }

  // ==================================================
  // GRAFIK BATANG DENGAN SUMBU X DAN Y
  // ==================================================

  Widget verticalChart({
    required List<double> primaryValues,
    List<double>? secondaryValues,
    required List<String> labels,
    required List<String> tooltips,
    required List<int> tickIndices,
    bool showPeakValue = false,
  }) {
    if (primaryValues.isEmpty) {
      return leadEmpty();
    }

    final length = primaryValues.length;

    double highest = 0.0;

    for (int i = 0; i < length; i++) {
      final secondary = secondaryValues == null ? 0.0 : secondaryValues[i];

      highest = math.max(highest, primaryValues[i] + secondary);
    }

    if (highest <= 0) {
      return leadEmpty();
    }

    final maxValue = chartMaximum(highest);

    final axisValues = maxValue == 1
        ? <double>[1.0, 0.0]
        : <double>[maxValue, maxValue / 2, 0.0];

    const double plotHeight = 115.0;
    const double topSpace = 18.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final axisWidth = 30.0;

        final plotWidth = math.max(1.0, constraints.maxWidth - axisWidth);

        final slotWidth = plotWidth / length;

        final barWidth = math.min(14.0, slotWidth * 0.70);

        return Column(
          children: [
            SizedBox(
              height: plotHeight + topSpace,
              child: Row(
                children: [
                  // SUMBU Y
                  SizedBox(
                    width: axisWidth,
                    child: Stack(
                      children: [
                        for (final value in axisValues)
                          Positioned(
                            right: 5,
                            top:
                                topSpace +
                                (1 - value / maxValue) * plotHeight -
                                5,
                            child: Text(
                              axisNumber(value),
                              style: const TextStyle(fontSize: 8, color: muted),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // BATANG GRAFIK
                  Expanded(
                    child: Stack(
                      children: [
                        // GARIS HORIZONTAL
                        for (final value in axisValues)
                          Positioned(
                            left: 0,
                            right: 0,
                            top:
                                topSpace +
                                (1 - value / maxValue) * (plotHeight - 1),
                            child: Container(height: 1, color: trackColor),
                          ),

                        Positioned.fill(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: List.generate(length, (index) {
                              final ai = primaryValues[index];

                              final cs = secondaryValues == null
                                  ? 0.0
                                  : secondaryValues[index];

                              final total = ai + cs;

                              return Expanded(
                                child: Tooltip(
                                  triggerMode: TooltipTriggerMode.tap,
                                  message: tooltips[index],
                                  child: SizedBox(
                                    height: plotHeight + topSpace,
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        if (showPeakValue && total == highest)
                                          Text(
                                            countText(total),
                                            style: const TextStyle(
                                              fontSize: 8,
                                              fontWeight: FontWeight.bold,
                                              color: textColor,
                                            ),
                                          ),

                                        Container(
                                          width: barWidth,
                                          height: cs / maxValue * plotHeight,
                                          color: orange,
                                        ),

                                        Container(
                                          width: barWidth,
                                          height: ai / maxValue * plotHeight,
                                          decoration: BoxDecoration(
                                            color: primary,
                                            borderRadius: BorderRadius.vertical(
                                              top: Radius.circular(
                                                cs > 0 ? 0 : 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 7),

            // SUMBU X
            Padding(
              padding: EdgeInsets.only(left: axisWidth),
              child: SizedBox(
                height: 15,
                child: Stack(
                  children: [
                    for (final index in tickIndices)
                      if (index >= 0 && index < length)
                        Align(
                          alignment: Alignment(
                            length == 1 ? 0 : -1 + (2 * index / (length - 1)),
                            -1,
                          ),
                          child: Text(
                            labels[index],
                            style: const TextStyle(fontSize: 7, color: muted),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ==================================================
  // PERCAKAPAN PER HARI
  // ==================================================

  double dailyAi(Map<String, dynamic> item) {
    return math.max(0.0, number(item['new']) - number(item['handed_over']));
  }

  List<int> dailyTickIndices(int length) {
    if (length <= 0) return [];

    if (length == 1) return [0];

    final count = math.min(6, length);

    return List.generate(
      count,
      (index) => (index * (length - 1) / (count - 1)).round(),
    );
  }

  Widget conversationChart() {
    final items = daily;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 5,
          children: [
            legend(primary, 'Ditangani AI'),
            legend(orange, 'Melibatkan petugas'),
          ],
        ),

        const SizedBox(height: 16),

        if (!hasDailyData)
          leadEmpty()
        else
          verticalChart(
            primaryValues: items.map(dailyAi).toList(),

            secondaryValues: items
                .map((item) => number(item['handed_over']))
                .toList(),

            labels: items.map((item) => shortDate(item['date'])).toList(),

            tooltips: items.map((item) {
              return '${fullDate(item['date'])}\n'
                  'Baru: ${countText(item['new'])}\n'
                  'Ditangani AI: '
                  '${countText(dailyAi(item))}\n'
                  'Melibatkan petugas: '
                  '${countText(item['handed_over'])}';
            }).toList(),

            tickIndices: dailyTickIndices(items.length),
          ),

        // Tetap tersedia meskipun grafik kosong.
        expandableTable(
          id: 'daily',
          child: dataTable(
            ['Tanggal', 'Baru', 'Ditangani AI', 'Melibatkan petugas'],
            items.map((item) {
              return [
                fullDate(item['date']),
                countText(item['new']),
                countText(dailyAi(item)),
                countText(item['handed_over']),
              ];
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // BARIS GRAFIK HORIZONTAL
  // ==================================================

  Widget progressRow(
    String title,
    double value,
    String trailing, {
    Color color = primary,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(
              title,
              style: const TextStyle(fontSize: 10, color: textColor),
            ),
          ),

          Expanded(
            flex: 4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: value.clamp(0.0, 1.0).toDouble(),
                minHeight: 6,
                backgroundColor: trackColor,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),

          const SizedBox(width: 8),

          SizedBox(
            width: 58,
            child: Text(
              trailing,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 9, color: muted),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // ALASAN DISERAHKAN KE PETUGAS
  // ==================================================

  String handoverLabel(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'takeover':
        return 'Diambil alih petugas';

      case 'user_request':
        return 'Minta bicara dengan petugas';

      case 'low_confidence':
      case 'uncertain':
        return 'Jawaban AI diragukan';

      case 'out_of_scope':
        return 'Di luar cakupan';

      case 'pricing':
      case 'cost':
        return 'Harga dan biaya';

      case 'system_error':
        return 'Error sistem';

      case 'emergency':
        return 'Darurat / gawat';

      case 'complaint':
      case 'patient_complaint':
        return 'Keluhan pasien';

      case 'medical':
      case 'medical_question':
        return 'Pertanyaan medis';

      default:
        return displayValue(value);
    }
  }

  Widget handoverChart() {
    final items = handoverReasons;

    final maximum = maximumCount(items);

    return Column(
      children: [
        if (!hasPositiveCount(items))
          leadEmpty()
        else
          for (final item in items)
            progressRow(
              handoverLabel(item['reason']),
              ratio(item['count'], maximum),
              countText(item['count']),
            ),

        expandableTable(
          id: 'handover',
          child: dataTable(
            ['Alasan', 'Jumlah'],
            items.map((item) {
              return [handoverLabel(item['reason']), countText(item['count'])];
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // ALUR PERCAKAPAN
  // ==================================================

  String funnelLabel(dynamic value) {
    switch (value?.toString()) {
      case 'greeting':
        return 'Sapaan';

      case 'product_info':
        return 'Info produk';

      case 'collecting_lead':
        return 'Mengumpulkan data';

      case 'lead_captured':
        return 'Lead tersimpan';

      default:
        return displayValue(value);
    }
  }

  Widget funnelChart() {
    final items = funnel;

    return Column(
      children: [
        if (!hasPositiveCount(items))
          leadEmpty()
        else
          for (final item in items)
            progressRow(
              funnelLabel(item['stage']),
              ratio(item['count'], totalConversations),
              '${countText(item['count'])} '
              '${percentage(item['count'], totalConversations)}',
            ),

        expandableTable(
          id: 'funnel',
          child: dataTable(
            ['Tahap', 'Jumlah', 'Persentase'],
            items.map((item) {
              return [
                funnelLabel(item['stage']),
                countText(item['count']),
                percentage(item['count'], totalConversations),
              ];
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // JAM TERSIBUK
  // ==================================================

  String hourLabel(int hour) {
    return hour.toString().padLeft(2, '0');
  }

  Widget busyHoursChart() {
    final values = hours.map(number).toList();

    return Column(
      children: [
        if (!hasHourData)
          leadEmpty()
        else
          verticalChart(
            primaryValues: values,

            labels: List.generate(values.length, (index) => hourLabel(index)),

            tooltips: List.generate(
              values.length,
              (index) =>
                  '${hourLabel(index)}:00 – '
                  '${hourLabel(index)}:59\n'
                  '${countText(values[index])} pesan masuk',
            ),

            tickIndices: [0, 3, 6, 9, 12, 15, 18, 21, 23],

            showPeakValue: true,
          ),

        expandableTable(
          id: 'hours',
          child: dataTable(
            ['Jam', 'Pesan masuk'],
            List.generate(
              values.length,
              (index) => [
                '${hourLabel(index)}:00 – '
                    '${hourLabel(index)}:59',
                countText(values[index]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // LEAD
  // ==================================================

  String leadStatus(dynamic value) {
    switch (value?.toString()) {
      case 'new':
        return 'Baru';

      case 'contacted':
        return 'Sudah dihubungi';

      case 'won':
        return 'Berhasil';

      case 'lost':
        return 'Tidak jadi';

      default:
        return displayValue(value);
    }
  }

  Widget leadChart() {
    final total = leads['total'];

    final statuses = asList(leads['by_status']);

    final products = asList(leads['top_products']);

    final maximum = maximumCount(statuses);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (number(total) <= 0 || !hasPositiveCount(statuses))
          leadEmpty()
        else
          for (final item in statuses)
            progressRow(
              leadStatus(item['status']),
              ratio(item['count'], maximum),
              '${countText(item['count'])} '
              '${percentage(item['count'], total)}',
            ),

        // Tetap dapat dibuka saat total lead = 0.
        expandableTable(
          id: 'lead_status',
          label: 'Tabel status lead',
          child: dataTable(
            ['Status', 'Jumlah', 'Persentase'],
            statuses.map((item) {
              return [
                leadStatus(item['status']),
                countText(item['count']),
                percentage(item['count'], total),
              ];
            }).toList(),
          ),
        ),

        if (products.isNotEmpty)
          expandableTable(
            id: 'lead_products',
            label: 'Produk paling diminati',
            child: dataTable(
              ['Produk', 'Jumlah'],
              products.map((item) {
                return [displayValue(item['title']), countText(item['count'])];
              }).toList(),
            ),
          ),
      ],
    );
  }

  // ==================================================
  // KOTAK INFORMASI
  // ==================================================

  Widget informationBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F5F7),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        message,
        style: const TextStyle(fontSize: 9, color: muted, height: 1.4),
      ),
    );
  }

  // ==================================================
  // WAKTU RESPONS AI DAN PETUGAS
  // ==================================================

  String responseDuration(Map<String, dynamic> data, String field) {
    final replies = asNumber(data['replies']);

    if (replies == null || replies <= 0) {
      return '—';
    }

    return durationText(data[field]);
  }

  String get responseSubtitle {
    if (totalReplies <= 0) {
      return 'Belum ada balasan pada rentang ini.';
    }

    return 'Lama pasien menunggu tiap balasan · '
        '${countText(totalReplies)} balasan '
        'pada rentang ini.';
  }

  String get staffUnansweredText {
    final unanswered = asNumber(responseTimes['staff_unanswered']);

    if (unanswered == null) {
      return 'Data penantian petugas tidak tersedia.';
    }

    if (unanswered == 0) {
      return 'Semua penantian yang dialihkan ke '
          'petugas pada rentang ini mendapat balasan.';
    }

    return '${countText(unanswered)} penantian '
        'tidak dibalas petugas sampai percakapan '
        'dikembalikan otomatis ke AI '
        '(tidak masuk rata-rata petugas).';
  }

  Widget responseTimeTable() {
    return Column(
      children: [
        dataTable(
          ['', 'AI', 'Petugas'],
          [
            [
              'Rata-rata',
              responseDuration(aiResponse, 'avg_seconds'),
              responseDuration(staffResponse, 'avg_seconds'),
            ],
            [
              'Median',
              responseDuration(aiResponse, 'median_seconds'),
              responseDuration(staffResponse, 'median_seconds'),
            ],
            [
              'Persentil 90',
              responseDuration(aiResponse, 'p90_seconds'),
              responseDuration(staffResponse, 'p90_seconds'),
            ],
            [
              'Jumlah balasan',
              countText(aiResponse['replies']),
              countText(staffResponse['replies']),
            ],
          ],
        ),

        const SizedBox(height: 8),

        informationBox(staffUnansweredText),
      ],
    );
  }

  // ==================================================
  // PENUTUPAN PERCAKAPAN
  // ==================================================

  String get closureSubtitle {
    return '${countText(closures['closed'])} '
        'percakapan selesai pada rentang ini · '
        '${countText(closures['still_open'])} '
        'dibuka pada rentang ini dan belum selesai.';
  }

  Widget closureChart() {
    final total = closures['closed'];

    final agents = asList(closures['by_agent']);

    final items = <Map<String, dynamic>>[
      {'title': 'Ditutup AI', 'count': closures['by_ai'], 'color': primary},
      {
        'title': 'Ditutup petugas',
        'count': closures['by_human'],
        'color': orange,
      },
      {
        'title': 'Ditutup otomatis (24 jam)',
        'count': closures['by_system'],
        'color': systemColor,
      },

      if (number(closures['unknown']) > 0)
        {
          'title': 'Tidak diketahui',
          'count': closures['unknown'],
          'color': muted,
        },
    ];

    final maximum = maximumCount(items);

    return Column(
      children: [
        // Penutupan tidak bergantung pada jumlah
        // percakapan baru.
        if (number(total) <= 0)
          leadEmpty()
        else
          for (final item in items)
            progressRow(
              displayValue(item['title']),
              ratio(item['count'], maximum),
              '${countText(item['count'])} '
              '${percentage(item['count'], total)}',
              color: item['color'] as Color,
            ),

        if (agents.isNotEmpty) ...[
          const SizedBox(height: 5),

          dataTable(
            ['Petugas', 'Selesai', 'Rata-rata tangani'],
            agents.map((agent) {
              return [
                displayValue(agent['name']),
                countText(agent['closed']),
                minutesText(agent['avg_minutes']),
              ];
            }).toList(),
          ),
        ],

        expandableTable(
          id: 'closures',
          child: dataTable(
            ['Ditutup oleh', 'Jumlah', 'Persentase'],
            items.map((item) {
              return [
                displayValue(item['title']),
                countText(item['count']),
                percentage(item['count'], total),
              ];
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // HASIL AKHIR PERCAKAPAN
  // ==================================================

  String resolutionLabel(dynamic value) {
    switch (value?.toString()) {
      case 'unspecified':
        return 'Tanpa keterangan (otomatis)';

      case 'answered':
        return 'Pertanyaan terjawab';

      case 'resolved':
        return 'Terselesaikan';

      case 'unresolved':
        return 'Belum terselesaikan';

      default:
        return displayValue(value);
    }
  }

  Widget resolutionChart() {
    final items = asList(closures['by_resolution']);

    final total = items.fold<num>(
      0,
      (sum, item) => sum + (asNumber(item['count']) ?? 0),
    );

    final maximum = maximumCount(items);

    return Column(
      children: [
        if (!hasPositiveCount(items))
          leadEmpty()
        else
          for (final item in items)
            progressRow(
              resolutionLabel(item['resolution']),
              ratio(item['count'], maximum),
              '${countText(item['count'])} '
              '${percentage(item['count'], total)}',
            ),

        expandableTable(
          id: 'resolutions',
          child: dataTable(
            ['Hasil akhir', 'Jumlah', 'Persentase'],
            items.map((item) {
              return [
                resolutionLabel(item['resolution']),
                countText(item['count']),
                percentage(item['count'], total),
              ];
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // KONTRIBUSI PETUGAS
  // ==================================================

  Widget staffTable() {
    final items = staff;

    final hasActivity = items.any(
      (item) =>
          number(item['replies']) > 0 ||
          number(item['takeovers']) > 0 ||
          number(item['releases']) > 0,
    );

    if (!hasActivity) {
      return leadEmpty(
        message:
            'Belum ada aktivitas petugas '
            'pada rentang ini.',
      );
    }

    return dataTable(
      ['Petugas', 'Balasan', 'Ambil alih', 'Dikembalikan'],
      items.map((item) {
        return [
          displayValue(item['name']),
          countText(item['replies']),
          countText(item['takeovers']),
          countText(item['releases']),
        ];
      }).toList(),
    );
  }

  // ==================================================
  // ITEM PANDUAN CARA ANGKA DIHITUNG
  // ==================================================

  Widget calculationItem(String title, String description) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            description,
            style: const TextStyle(fontSize: 10, height: 1.5, color: muted),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // CARA ANGKA DIHITUNG — SESUAI WEBSITE
  // ==================================================

  Widget calculationGuide() {
    return InkWell(
      borderRadius: BorderRadius.circular(11),

      onTap: () {
        setState(() {
          showCalculationGuide = !showCalculationGuide;
        });
      },

      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  showCalculationGuide
                      ? Icons.arrow_drop_down
                      : Icons.arrow_right,
                  color: textColor,
                  size: 20,
                ),

                const SizedBox(width: 3),

                const Expanded(
                  child: Text(
                    'Cara angka dihitung',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),

            if (showCalculationGuide) ...[
              const SizedBox(height: 10),

              calculationItem(
                'Percakapan baru',
                'Percakapan yang dibuka pada rentang waktu, '
                    'dihitung menurut zona waktu tenant.',
              ),

              calculationItem(
                'Ditangani AI',
                'Percakapan yang tidak pernah melibatkan '
                    'petugas. Dikembalikan ke AI setelah '
                    'ditangani petugas tidak mengubah '
                    'hitungan ini.',
              ),

              calculationItem(
                'Waktu respons AI dan petugas',
                'Lama pasien menunggu: dari pesan pasien '
                    'tertua yang belum dibalas sampai balasan '
                    'yang mengakhiri penantian itu, dipisah '
                    'menurut pengirim balasan (AI atau petugas), '
                    'pada semua balasan di rentang waktu, '
                    'bukan hanya yang pertama. Beberapa pesan '
                    'beruntun dihitung satu penantian. Pesan '
                    '"petugas belum sempat membalas" yang '
                    'dikirim otomatis bukan respons; '
                    'jumlahnya ditampilkan terpisah agar '
                    'rata-rata petugas tidak tampak lebih '
                    'baik karena penantian terlama dibuang.',
              ),

              calculationItem(
                'Ditutup oleh',
                'Percakapan yang selesai pada rentang waktu, '
                    'menurut waktu penutupannya. "AI" ditutup '
                    'asisten setelah pasien berpamitan; '
                    '"Petugas" ditutup lewat tombol Selesaikan '
                    'di inbox; "Otomatis" ditutup sistem setelah '
                    '24 jam tanpa pesan. Rata-rata waktu tangani '
                    'petugas dihitung dari saat petugas '
                    'dilibatkan sampai percakapan ditutup. '
                    'Percakapan yang ditutup sebelum fitur ini '
                    'ada dihitung sebagai otomatis.',
              ),

              calculationItem(
                'Respons pertama',
                'Selang waktu dari pesan pertama pasien/'
                    'calon pelanggan sampai balasan pertama '
                    '(AI atau petugas). Percakapan yang belum '
                    'dibalas dihitung terpisah. Persentil 90 '
                    'memakai metode peringkat terdekat.',
              ),

              calculationItem(
                'Alur percakapan',
                'Seberapa jauh tahap terakhir sebuah '
                    'percakapan. Tahap "selesai" tidak '
                    'menunjukkan sejauh mana ia berjalan, '
                    'sehingga dihitung di langkah pertama.',
              ),

              calculationItem(
                'Jam tersibuk',
                'Pesan masuk menurut jam '
                    '(zona waktu tenant).',
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==================================================
  // ERROR STATE
  // ==================================================

  Widget errorCard() {
    return sectionCard(
      title: 'Data belum dapat dimuat',
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: primary, size: 28),

          const SizedBox(height: 8),

          Text(
            errorMessage ?? 'Terjadi kesalahan.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: textColor),
          ),

          TextButton(
            onPressed: loadDashboard,
            child: const Text('Coba lagi', style: TextStyle(color: primary)),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // TAMPILAN UTAMA DASHBOARD
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      body: SafeArea(
        child: Column(
          children: [
            // HEADER PILARCARE
            header(),

            Expanded(
              child: RefreshIndicator(
                color: primary,
                onRefresh: loadDashboard,

                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),

                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 20),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      // JUDUL DASHBOARD
                      Text(
                        'Dasbor $tenantName',
                        style: const TextStyle(
                          fontSize: 18,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),

                      const SizedBox(height: 5),

                      // KETERANGAN PERIODE
                      Text(
                        '$periodText · $assistantName',
                        style: const TextStyle(fontSize: 9, color: muted),
                      ),

                      const SizedBox(height: 17),

                      // FILTER TANGGAL & UNDUH CSV
                      dateFilters(),

                      const SizedBox(height: 10),

                      // LOADING
                      if (isLoading)
                        const SizedBox(
                          height: 220,
                          child: Center(
                            child: CircularProgressIndicator(color: primary),
                          ),
                        )
                      // ERROR
                      else if (errorMessage != null)
                        errorCard()
                      // DATA LAPORAN & ANALITIK
                      else ...[
                        aiHandlingCard(),

                        statCard(
                          'Percakapan baru',
                          countText(totalConversations),
                          'Dalam $selectedDays hari',
                        ),

                        statCard(
                          'Melibatkan petugas',
                          countText(totalHandover),
                          hasConversations
                              ? '${percentage(totalHandover, totalConversations)} dari semua percakapan'
                              : '',
                        ),

                        statCard(
                          'Respons pertama (median)',
                          number(firstResponse['answered']) > 0
                              ? durationText(firstResponse['median_seconds'])
                              : '—',
                          '${countText(firstResponse['answered'])} percakapan dibalas',
                        ),

                        statCard(
                          'Respons pertama (p90)',
                          number(firstResponse['answered']) > 0
                              ? durationText(firstResponse['p90_seconds'])
                              : '—',
                          firstResponseStatus,
                        ),

                        statCard(
                          'Lead tertangkap',
                          countText(leads['total']),
                          'Calon pelanggan dengan data lengkap',
                        ),

                        sectionCard(
                          title: 'Percakapan per hari',
                          subtitle:
                              'Percakapan baru, dibagi yang selesai oleh AI '
                              'dan yang melibatkan petugas.',
                          child: conversationChart(),
                        ),

                        sectionCard(
                          title: 'Alasan diserahkan ke petugas',
                          subtitle:
                              'Alasan pertama sebuah percakapan '
                              'melibatkan petugas.',
                          child: handoverChart(),
                        ),

                        sectionCard(
                          title: 'Alur percakapan',
                          subtitle:
                              'Percakapan yang sampai di tiap tahap penjualan.',
                          child: funnelChart(),
                        ),

                        sectionCard(
                          title: 'Jam tersibuk',
                          subtitle: 'Pesan masuk menurut jam ($timezone).',
                          child: busyHoursChart(),
                        ),

                        sectionCard(
                          title: 'Lead',
                          subtitle:
                              'Calon pelanggan yang ditangkap asisten '
                              'pada rentang ini.',
                          child: leadChart(),
                        ),

                        sectionCard(
                          title: 'Waktu respons AI dan petugas',
                          subtitle: responseSubtitle,
                          child: responseTimeTable(),
                        ),

                        sectionCard(
                          title: 'Penutupan percakapan',
                          subtitle: closureSubtitle,
                          child: closureChart(),
                        ),

                        sectionCard(
                          title: 'Hasil akhir percakapan',
                          subtitle:
                              'Bagaimana percakapan yang ditutup berakhir.',
                          child: resolutionChart(),
                        ),

                        sectionCard(
                          title: 'Kontribusi petugas',
                          subtitle: 'Dari catatan aktivitas inbox.',
                          child: staffTable(),
                        ),
                      ],

                      calculationGuide(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
