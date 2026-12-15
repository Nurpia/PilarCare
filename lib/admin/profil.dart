import 'package:flutter/material.dart';

import '../services/pengguna_akses_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  Map<String, dynamic>? _profile;

  bool _loading = false;

  String? _errorMessage;

  // ==========================================
  // INITIAL LOAD
  // ==========================================

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  // ==========================================
  // AMBIL PROFIL DARI API
  // ==========================================

  Future<void> loadProfile() async {
    if (!mounted || _loading) return;

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final data = await PenggunaAksesService.fetchMe();

      if (!mounted) return;

      setState(() {
        _profile = data;
        _errorMessage = null;
      });

      debugPrint('PROFIL: Berhasil mengambil informasi akun');
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _profile = null;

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
  // HELPER DATA
  // ==========================================

  String _text(dynamic value, [String fallback = '—']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  String _roleLabel(dynamic role) {
    return PenggunaAksesService.roleLabel(role);
  }

  String _initial(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2);

    final initials = words.map((word) => word[0].toUpperCase()).join();

    return initials.isEmpty ? '?' : initials;
  }

  String _verticalLabel(dynamic value) {
    final vertical = _text(value, '');

    if (vertical.isEmpty) {
      return 'Belum tersedia';
    }

    switch (vertical.toLowerCase()) {
      case 'sales':
        return 'Sales';

      default:
        return vertical[0].toUpperCase() + vertical.substring(1);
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

      child: child,
    );
  }

  // ==========================================
  // BUILD HALAMAN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_loading)
          const LinearProgressIndicator(color: primaryColor, minHeight: 2),

        Expanded(
          child: RefreshIndicator(
            color: primaryColor,
            onRefresh: loadProfile,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              children: [
                // HEADER HALAMAN
                Row(
                  children: [
                    const Expanded(
                      child: Heading(
                        'Profil Pengguna',

                        subtitle: 'Informasi akun PilarCare.',
                      ),
                    ),

                    IconButton(
                      tooltip: 'Perbarui profil',

                      onPressed: _loading ? null : loadProfile,

                      icon: const Icon(Icons.refresh, color: primaryColor),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // ERROR HANDLING
                if (_errorMessage != null) _buildError(),

                // LOADING AWAL
                if (_profile == null && _loading)
                  const Padding(
                    padding: EdgeInsets.all(30),

                    child: Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    ),
                  ),

                // INFORMASI PROFIL
                if (_profile != null) ...[
                  _buildProfileCard(),

                  _buildInformationCard(),

                  const SizedBox(height: 8),

                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,

                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 16,
                        color: Colors.grey,
                      ),

                      SizedBox(width: 6),

                      Flexible(
                        child: Text(
                          'Informasi akun bersumber '
                          'dari server PilarCare.',

                          textAlign: TextAlign.center,

                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // CARD PROFIL UTAMA
  // ==========================================

  Widget _buildProfileCard() {
    final name = _text(_profile?['name']);

    final email = _text(_profile?['email']);

    final role = _roleLabel(_profile?['role']);

    return _card(
      Padding(
        padding: const EdgeInsets.all(24),

        child: SizedBox(
          width: double.infinity,

          child: Column(
            children: [
              // AVATAR DINAMIS
              CircleAvatar(
                radius: 42,

                backgroundColor: primaryColor,

                child: Text(
                  _initial(name),

                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // NAMA PENGGUNA
              Text(
                name,

                textAlign: TextAlign.center,

                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF252525),
                ),
              ),

              const SizedBox(height: 6),

              // EMAIL PENGGUNA
              Text(
                email,

                textAlign: TextAlign.center,

                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),

              const SizedBox(height: 14),

              // PERAN PENGGUNA
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),

                decoration: BoxDecoration(
                  color: const Color(0xFFE5F4F1),

                  borderRadius: BorderRadius.circular(20),
                ),

                child: Row(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: primaryColor,
                      size: 17,
                    ),

                    const SizedBox(width: 7),

                    Flexible(
                      child: Text(
                        role == 'Admin' ? 'Administrator' : role,

                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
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
    );
  }

  // ==========================================
  // CARD INFORMASI AKUN
  // ==========================================

  Widget _buildInformationCard() {
    return _card(
      Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const Text(
              'Informasi akun',

              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 16),

            _buildInfoRow(
              Icons.person_outline,
              'Nama lengkap',
              _text(_profile?['name']),
            ),

            _buildInfoRow(
              Icons.email_outlined,
              'Email',
              _text(_profile?['email']),
            ),

            _buildInfoRow(
              Icons.shield_outlined,
              'Peran pengguna',
              _roleLabel(_profile?['role']),
            ),

            _buildInfoRow(
              Icons.business_outlined,
              'Perusahaan',
              _text(_profile?['tenant_name']),
            ),

            _buildInfoRow(
              Icons.work_outline,
              'Bidang operasional',
              _verticalLabel(_profile?['vertical']),
            ),

            _buildInfoRow(
              Icons.badge_outlined,
              'ID pengguna',
              _text(_profile?['id']),
              showDivider: false,
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // HELPER INFORMASI
  // ==========================================

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value, {
    bool showDivider = true,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),

          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,

            children: [
              Container(
                width: 42,
                height: 42,

                decoration: BoxDecoration(
                  color: const Color(0xFFE5F4F1),

                  borderRadius: BorderRadius.circular(9),
                ),

                child: Icon(icon, color: primaryColor, size: 21),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      label,

                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                      ),
                    ),

                    const SizedBox(height: 5),

                    SelectableText(
                      value,

                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF252525),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (showDivider) Divider(height: 1, color: Colors.grey.shade200),
      ],
    );
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  Widget _buildError() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(14),

      margin: const EdgeInsets.only(bottom: 14),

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
                  'Gagal memuat profil',

                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.red,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            _errorMessage ?? '',

            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),

          TextButton(
            onPressed: _loading ? null : loadProfile,

            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
