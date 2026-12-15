import 'package:flutter/material.dart';

import 'patient_detail_page.dart';
import 'conversation_store.dart';

class ConversationPage extends StatefulWidget {
  final String conversationId;

  const ConversationPage({super.key, required this.conversationId});

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  final TextEditingController _messageController = TextEditingController();

  final ConversationStore store = ConversationStore.instance;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        store.fetchConversationMessages(widget.conversationId);
      }
    });
  }

  Conversation get _conversation => store.findById(widget.conversationId)!;

  bool get _isAIActive => _conversation.isHandledByAI;

  bool get _isFinished => _conversation.isFinished;

  List<Map<String, dynamic>> get _messages => _conversation.messages;

  // =============================================
  // MENJALANKAN TINDAKAN KE BACKEND
  // =============================================
  Future<void> _runAction(
    Future<void> Function() action,
    String success,
  ) async {
    if (store.isBusy(widget.conversationId)) {
      return;
    }

    try {
      await action();

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ConversationStore.describeError(e))),
      );
    }
  }

  // =============================================
  // AMBIL ALIH PERCAKAPAN
  // =============================================
  Future<void> _takeOver() {
    return _runAction(
      () => store.takeOver(widget.conversationId),
      'Percakapan diambil alih',
    );
  }

  // =============================================
  // KEMBALIKAN KE AI
  // =============================================
  Future<void> _returnToAI() {
    return _runAction(
      () => store.returnToAI(widget.conversationId),
      'Percakapan dikembalikan ke AI',
    );
  }

  // =============================================
  // SELESAIKAN PERCAKAPAN
  // =============================================
  Future<void> _finishConversation() {
    return _runAction(
      () => store.finishConversation(widget.conversationId),
      'Percakapan telah diselesaikan',
    );
  }

  // =============================================
  // KIRIM PESAN
  // =============================================
  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();

    if (text.isEmpty ||
        _isFinished ||
        _isAIActive ||
        store.isBusy(widget.conversationId)) {
      return;
    }

    try {
      await store.sendMessage(
        id: widget.conversationId,
        text: text,
        sender: 'CS',
      );

      if (!mounted) return;

      if (_messageController.text.trim() == text) {
        _messageController.clear();
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ConversationStore.describeError(e))),
      );
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  // =============================================
  // TAMPILAN CHAT
  // =============================================
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, child) {
        final conversation = store.findById(widget.conversationId);

        if (conversation == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Percakapan')),
            body: const Center(child: Text('Percakapan tidak tersedia.')),
          );
        }

        final busy = store.isBusy(widget.conversationId);

        final blocked = busy || conversation.isLocalOnly;

        final messageError = store.messageError(widget.conversationId);

        return Scaffold(
          backgroundColor: const Color(0xFFF7F8FA),

          resizeToAvoidBottomInset: true,

          // =====================================
          // HEADER
          // =====================================
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,

            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFF263238)),
              onPressed: () => Navigator.pop(context),
            ),

            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conversation.phone,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263238),
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  _isFinished
                      ? 'Percakapan selesai'
                      : _isAIActive
                      ? 'Ditangani AI'
                      : 'Ditangani Petugas',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF009688),
                  ),
                ),
              ],
            ),

            actions: [
              IconButton(
                icon: const Icon(Icons.info_outline, color: Color(0xFF009688)),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PatientDetailPage(
                        conversationId: widget.conversationId,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),

          // =====================================
          // BODY
          // =====================================
          body: Column(
            children: [
              // =================================
              // TOMBOL PENGELOLAAN PERCAKAPAN
              // =================================
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: (_isFinished || blocked)
                            ? null
                            : _isAIActive
                            ? _takeOver
                            : _returnToAI,

                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),

                          foregroundColor: Colors.white,

                          disabledBackgroundColor: const Color(0xFFE8ECEF),

                          elevation: 0,

                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),

                        child: Text(
                          _isAIActive ? 'Ambil alih' : 'Kembalikan ke AI',
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: OutlinedButton(
                        onPressed: (_isFinished || blocked)
                            ? null
                            : _finishConversation,

                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF263238),

                          side: const BorderSide(color: Color(0xFFE0E4E8)),

                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),

                        child: Text(_isFinished ? 'Selesai' : 'Selesaikan'),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // =================================
              // RIWAYAT PERCAKAPAN
              // =================================
              Expanded(
                child: store.isLoadingMessages(widget.conversationId)
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF0D9488),
                        ),
                      )
                    : messageError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(messageError, textAlign: TextAlign.center),

                              if (!conversation.isLocalOnly)
                                TextButton(
                                  onPressed: () {
                                    store.fetchConversationMessages(
                                      widget.conversationId,
                                    );
                                  },
                                  child: const Text('Coba lagi'),
                                ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),

                        itemCount: _messages.length + 1,

                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return const Padding(
                              padding: EdgeInsets.only(bottom: 16),
                              child: Center(
                                child: Text(
                                  'Hari ini',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                            );
                          }

                          final message = _messages[index - 1];

                          return _buildMessage(message);
                        },
                      ),
              ),

              // =================================
              // STATUS PETUGAS
              // =================================
              Container(
                width: double.infinity,
                color: Colors.white,

                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),

                child: Row(
                  children: [
                    Icon(
                      _isAIActive
                          ? Icons.smart_toy_outlined
                          : Icons.headset_mic_outlined,
                      size: 14,
                      color: const Color(0xFF009688),
                    ),

                    const SizedBox(width: 6),

                    Expanded(
                      child: Text(
                        _isFinished
                            ? 'Percakapan telah selesai'
                            : _isAIActive
                            ? 'AI aktif membalas'
                            : 'Ditangani petugas · AI nonaktif',

                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // =================================
              // INPUT PESAN
              // =================================
              SafeArea(
                top: false,

                child: Container(
                  color: Colors.white,

                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),

                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _messageController,

                          minLines: 1,
                          maxLines: 4,

                          enabled: !_isFinished && !_isAIActive && !blocked,

                          textInputAction: TextInputAction.send,

                          onSubmitted: (_) => _sendMessage(),

                          decoration: InputDecoration(
                            hintText: (_isFinished || _isAIActive)
                                ? 'Harap ambil alih dulu...'
                                : 'Tulis balasan...',

                            prefixIcon: const Icon(
                              Icons.attach_file,
                              color: Colors.grey,
                            ),

                            filled: true,

                            fillColor: const Color(0xFFF7F8FA),

                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
                            ),

                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),

                              borderSide: const BorderSide(
                                color: Color(0xFFE0E4E8),
                              ),
                            ),

                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),

                              borderSide: const BorderSide(
                                color: Color(0xFFE0E4E8),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488),
                          borderRadius: BorderRadius.circular(12),
                        ),

                        child: IconButton(
                          onPressed: _isFinished || _isAIActive || blocked
                              ? null
                              : _sendMessage,

                          icon: const Icon(Icons.send, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =============================================
  // BUBBLE PESAN
  // =============================================
  Widget _buildMessage(Map<String, dynamic> message) {
    final sender = message['sender'] as String;

    // PESAN SISTEM
    if (sender == 'System') {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),

          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),

          decoration: BoxDecoration(
            color: const Color(0xFFFFF3D9),
            borderRadius: BorderRadius.circular(20),
          ),

          child: Text(
            '${message['text']} · ${message['time']}',

            style: const TextStyle(fontSize: 11, color: Color(0xFF9A6500)),
          ),
        ),
      );
    }

    final isPatient = sender == 'Pasien';
    final isAI = sender == 'AI';

    final Color bubbleColor = isPatient
        ? Colors.white
        : isAI
        ? const Color(0xFFE5F4EF)
        : const Color(0xFFFFF2DB);

    final Color senderColor = isPatient
        ? const Color(0xFF263238)
        : isAI
        ? const Color(0xFF087F66)
        : const Color(0xFF9A6500);

    return Align(
      alignment: isPatient ? Alignment.centerLeft : Alignment.centerRight,

      child: Container(
        width: MediaQuery.of(context).size.width * 0.78,

        margin: const EdgeInsets.only(bottom: 10),

        padding: const EdgeInsets.all(12),

        decoration: BoxDecoration(
          color: bubbleColor,

          borderRadius: BorderRadius.circular(12),

          border: isPatient ? Border.all(color: const Color(0xFFE0E4E8)) : null,
        ),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isPatient
                        ? 'Pasien'
                        : isAI
                        ? 'Asisten · AI'
                        : sender == 'CS'
                        ? 'Petugas'
                        : 'Pengirim tidak diketahui',

                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: senderColor,
                    ),
                  ),
                ),

                const Text(
                  'Riwayat',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),

            const SizedBox(height: 6),

            Text(
              message['text'] ?? '',

              style: const TextStyle(fontSize: 13, color: Color(0xFF263238)),
            ),

            const SizedBox(height: 5),

            Align(
              alignment: Alignment.bottomRight,

              child: Text(
                message['time'] ?? '',

                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
