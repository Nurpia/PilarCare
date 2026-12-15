import 'package:flutter/material.dart';

import 'chat_page.dart';
import 'conversation_store.dart';
import 'add_contact_page.dart';

class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  static const Color primaryGreen = Color(0xFF0C927C);

  String selectedTab = 'CS';
  String selectedFilter = 'Semua';

  final ConversationStore store = ConversationStore.instance;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        store.fetchAllConversations();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: store,
          builder: (context, child) {
            final conversations = selectedTab == 'CS'
                ? store.csConversations
                : store.aiConversations;

            final filteredConversations = selectedFilter == 'Semua'
                ? conversations
                : conversations
                      .where(
                        (c) =>
                            c.label.trim().toLowerCase() ==
                            selectedFilter.trim().toLowerCase(),
                      )
                      .toList();

            return Column(
              children: [
                // =====================================
                // HEADER
                // =====================================
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 27,
                        height: 27,
                        child: CustomPaint(
                          painter: InboxPlusLogoPainter(color: primaryGreen),
                        ),
                      ),

                      const SizedBox(width: 6),

                      const Text(
                        'PilarCare',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: primaryGreen,
                        ),
                      ),

                      const Spacer(),

                      IconButton(
                        onPressed: () {},
                        icon: const Icon(
                          Icons.search,
                          color: Color(0xFF344054),
                        ),
                      ),

                      const SizedBox(width: 4),

                      // TOMBOL TAMBAH KONTAK
                      Material(
                        color: primaryGreen,
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const AddContactPage(),
                              ),
                            );
                          },
                          child: const SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(Icons.add, color: Colors.white),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      IconButton(
                        onPressed: () {},
                        icon: const Icon(Icons.menu, color: Color(0xFF667085)),
                      ),
                    ],
                  ),
                ),

                // =====================================
                // TAB CS DAN AI
                // =====================================
                Row(children: [_buildTab('CS'), _buildTab('AI')]),

                const Divider(height: 1),

                // =====================================
                // FILTER
                // =====================================
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      _buildFilter('Semua'),
                      _buildFilter('Darurat'),
                      _buildFilter('Keluhan'),
                      _buildFilter('Pertanyaan Medis'),
                      _buildFilter('Tanya Biaya'),
                      _buildFilter('Minta Petugas'),
                      _buildFilter('Di Luar Cakupan'),
                      _buildFilter('AI Tidak Yakin'),
                      _buildFilter('Gangguan Sistem'),
                    ],
                  ),
                ),

                // =====================================
                // INFORMASI ANTREAN
                // =====================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE1E6EA)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.headset_mic_outlined,
                          color: primaryGreen,
                          size: 20,
                        ),

                        SizedBox(width: 10),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Perlu perhatian petugas',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                  color: Color(0xFF344054),
                                ),
                              ),

                              SizedBox(height: 4),

                              Text(
                                'Hanya percakapan yang memerlukan '
                                'bantuan atau sudah ditangani petugas.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF667085),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // =====================================
                // JUDUL ANTREAN
                // =====================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Text(
                        selectedTab == 'CS' ? 'ANTREAN PETUGAS' : 'ANTREAN AI',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF667085),
                        ),
                      ),

                      const Spacer(),

                      Text(
                        store.errorMessage != null
                            ? '— percakapan'
                            : '${filteredConversations.length} percakapan',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF667085),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // =====================================
                // DAFTAR PERCAKAPAN
                // =====================================
                Expanded(
                  child: store.isLoading
                      ? const Center(
                          child: CircularProgressIndicator(color: primaryGreen),
                        )
                      : store.errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: primaryGreen,
                                ),

                                const SizedBox(height: 8),

                                Text(
                                  store.errorMessage!,
                                  textAlign: TextAlign.center,
                                ),

                                TextButton(
                                  onPressed: store.fetchAllConversations,
                                  child: const Text('Coba lagi'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : filteredConversations.isEmpty
                      ? LayoutBuilder(
                          builder: (context, constraints) => RefreshIndicator(
                            color: primaryGreen,
                            onRefresh: store.fetchAllConversations,
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height: constraints.maxHeight,
                                  child: const Center(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.done_all,
                                          size: 14,
                                          color: Color(0xFF98A2B3),
                                        ),

                                        SizedBox(width: 6),

                                        Text(
                                          'Tidak ada percakapan lain di antrean ini',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF98A2B3),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          color: primaryGreen,
                          onRefresh: store.fetchAllConversations,
                          child: ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: filteredConversations.length,
                            itemBuilder: (context, index) {
                              final conversation = filteredConversations[index];

                              return _buildConversationCard(conversation);
                            },
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // =============================================
  // KARTU PERCAKAPAN
  // =============================================
  Widget _buildConversationCard(Conversation conversation) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  ConversationPage(conversationId: conversation.id),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE1E6EA)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: Color(0xFFE9EEF1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_outline,
                  color: Color(0xFF667085),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.phone,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF344054),
                            ),
                          ),
                        ),

                        Text(
                          conversation.lastTime,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF667085),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      conversation.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF667085),
                      ),
                    ),

                    const SizedBox(height: 14),

                    Wrap(
                      spacing: 6,
                      children: [
                        if (conversation.label.isNotEmpty)
                          StatusLabel(text: conversation.label),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =============================================
  // TAB CS DAN AI
  // =============================================
  Widget _buildTab(String tab) {
    final isSelected = selectedTab == tab;

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            selectedTab = tab;
            selectedFilter = 'Semua';
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? primaryGreen : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  tab == 'CS'
                      ? Icons.headset_mic_outlined
                      : Icons.smart_toy_outlined,
                  size: 15,
                  color: isSelected ? primaryGreen : const Color(0xFF667085),
                ),

                const SizedBox(width: 6),

                Text(
                  tab == 'CS'
                      ? 'CS (${store.errorMessage != null ? '—' : store.csCount})'
                      : 'AI (${store.errorMessage != null ? '—' : store.aiCount})',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: isSelected ? primaryGreen : const Color(0xFF667085),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =============================================
  // FILTER PERCAKAPAN
  // =============================================
  Widget _buildFilter(String filter) {
    final isSelected = selectedFilter == filter;

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: () {
          setState(() {
            selectedFilter = filter;
          });
        },
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? primaryGreen : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: isSelected ? primaryGreen : const Color(0xFFE1E6EA),
            ),
          ),
          child: Text(
            filter,
            style: TextStyle(
              fontSize: 11,
              color: isSelected ? Colors.white : const Color(0xFF667085),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================
// LOGO PLUS - INBOX
// =============================================
class InboxPlusLogoPainter extends CustomPainter {
  final Color color;

  InboxPlusLogoPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final path = Path();

    path.moveTo(size.width * 0.40, size.height * 0.08);

    path.quadraticBezierTo(
      size.width * 0.30,
      size.height * 0.08,
      size.width * 0.30,
      size.height * 0.18,
    );

    path.lineTo(size.width * 0.30, size.height * 0.38);

    path.lineTo(size.width * 0.10, size.height * 0.38);

    path.quadraticBezierTo(
      size.width * 0.00,
      size.height * 0.38,
      size.width * 0.00,
      size.height * 0.50,
    );

    path.quadraticBezierTo(
      size.width * 0.00,
      size.height * 0.62,
      size.width * 0.10,
      size.height * 0.62,
    );

    path.lineTo(size.width * 0.30, size.height * 0.62);

    path.lineTo(size.width * 0.30, size.height * 0.82);

    path.quadraticBezierTo(
      size.width * 0.30,
      size.height * 0.92,
      size.width * 0.40,
      size.height * 0.92,
    );

    path.lineTo(size.width * 0.60, size.height * 0.92);

    path.quadraticBezierTo(
      size.width * 0.70,
      size.height * 0.92,
      size.width * 0.70,
      size.height * 0.82,
    );

    path.lineTo(size.width * 0.70, size.height * 0.62);

    path.lineTo(size.width * 0.90, size.height * 0.62);

    path.quadraticBezierTo(
      size.width,
      size.height * 0.62,
      size.width,
      size.height * 0.50,
    );

    path.quadraticBezierTo(
      size.width,
      size.height * 0.38,
      size.width * 0.90,
      size.height * 0.38,
    );

    path.lineTo(size.width * 0.70, size.height * 0.38);

    path.lineTo(size.width * 0.70, size.height * 0.18);

    path.quadraticBezierTo(
      size.width * 0.70,
      size.height * 0.08,
      size.width * 0.60,
      size.height * 0.08,
    );

    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant InboxPlusLogoPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

// =============================================
// STATUS PERCAKAPAN
// =============================================
class StatusLabel extends StatelessWidget {
  final String text;

  const StatusLabel({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 10, color: Color(0xFFD92D20)),
      ),
    );
  }
}
