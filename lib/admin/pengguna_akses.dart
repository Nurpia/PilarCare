import 'dart:async';

import 'package:flutter/material.dart';

import '../services/pengguna_akses_service.dart';
import '../pages/conversation_store.dart';
import 'widgets.dart';

enum _UserAction { create, edit, password, delete }

class PenggunaAksesPage extends StatefulWidget {
  const PenggunaAksesPage({super.key});

  @override
  State<PenggunaAksesPage> createState() => _PenggunaAksesPageState();
}

class _PenggunaAksesPageState extends State<PenggunaAksesPage> {
  List<UserData>? _users;
  UserData? _me;

  String _searchQuery = '';
  String _selectedRole = '';
  String _selectedStatus = '';

  bool _loading = false;
  bool _processing = false;

  String? _errorMessage;

  Timer? _refreshTimer;

  bool get _busy => _loading || _processing;

  bool get _canAccess => PenggunaAksesService.canAccess(_me?['role']);

  bool get _ready => _canAccess && _users != null && _errorMessage == null;

  // ==========================================
  // INITIAL LOAD DAN AUTO REFRESH
  // ==========================================

  @override
  void initState() {
    super.initState();

    loadUsers();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted ||
          _busy ||
          !TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      loadUsers();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  // ==========================================
  // AMBIL DATA PENGGUNA
  // ==========================================

  Future<void> _fetchData() async {
    final me = await PenggunaAksesService.fetchMe();

    if (!mounted) return;

    if (!PenggunaAksesService.canAccess(me['role'])) {
      throw StateError('Anda tidak memiliki akses ke modul pengguna.');
    }

    final users = await PenggunaAksesService.fetchUsers();

    if (!mounted) return;

    if (users.any((user) => user['tenant_id'] != me['tenant_id'])) {
      throw const FormatException(
        'Data pengguna tidak sesuai dengan perusahaan.',
      );
    }

    setState(() {
      _me = me;
      _users = users;
      _errorMessage = null;
    });
  }

  Future<void> loadUsers() async {
    if (!mounted || _busy) return;

    setState(() => _loading = true);

    try {
      await _fetchData();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _me = null;
        _users = null;

        _errorMessage = ConversationStore.describeError(error);
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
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

  String _role(dynamic role) {
    return PenggunaAksesService.roleLabel(role);
  }

  bool _isMe(UserData user) {
    return _me != null && user['id'] == _me?['id'];
  }

  bool _canManage(UserData user) {
    if (!_ready || _isMe(user)) return false;

    if (user['tenant_id'] != _me?['tenant_id']) {
      return false;
    }

    final roles = PenggunaAksesService.allowedRoles(_me?['role']);

    return roles.contains(user['role']);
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
  // FILTER PENGGUNA
  // ==========================================

  List<UserData> get _filteredUsers {
    final query = _searchQuery.trim().toLowerCase();

    return (_users ?? []).where((user) {
      final name = _text(user['name'], '').toLowerCase();

      final email = _text(user['email'], '').toLowerCase();

      final matchesSearch = name.contains(query) || email.contains(query);

      final matchesRole =
          _selectedRole.isEmpty || user['role'] == _selectedRole;

      final matchesStatus =
          _selectedStatus.isEmpty ||
          (_selectedStatus == 'true' && user['is_active'] == true) ||
          (_selectedStatus == 'false' && user['is_active'] == false);

      return matchesSearch && matchesRole && matchesStatus;
    }).toList();
  }

  // ==========================================
  // FORM TAMBAH DAN UBAH PENGGUNA
  // ==========================================

  Future<UserData?> _showUserForm({UserData? user}) async {
    final isEdit = user != null;

    final formKey = GlobalKey<FormState>();

    final roles = PenggunaAksesService.allowedRoles(_me?['role']);

    if (roles.isEmpty) return null;

    String name = _text(user?['name'], '');
    String email = _text(user?['email'], '');

    String role = user?['role']?.toString() ?? 'cs';

    if (!roles.contains(role)) {
      role = roles.first;
    }

    String password = '';
    String confirmPassword = '';

    bool active = user?['is_active'] != false;
    bool hidePassword = true;

    return showDialog<UserData>(
      context: context,

      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(
                isEdit ? 'Ubah pengguna' : 'Tambah pengguna',

                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),

              content: SizedBox(
                width: double.maxFinite,

                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,

                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        // EMAIL HANYA SAAT MEMBUAT AKUN
                        if (!isEdit) ...[
                          TextFormField(
                            keyboardType: TextInputType.emailAddress,

                            autocorrect: false,

                            decoration: _inputDecoration(
                              'Email',
                              Icons.email_outlined,
                            ),

                            onChanged: (value) {
                              email = value;
                            },

                            validator: (value) {
                              final text = value?.trim() ?? '';

                              if (text.isEmpty) {
                                return 'Email wajib diisi.';
                              }

                              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(text)) {
                                return 'Email tidak valid.';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 12),
                        ] else ...[
                          Text(
                            email,

                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),

                          const SizedBox(height: 14),
                        ],

                        // NAMA
                        TextFormField(
                          initialValue: name,

                          textCapitalization: TextCapitalization.words,

                          decoration: _inputDecoration(
                            'Nama lengkap',
                            Icons.person_outline,
                          ),

                          onChanged: (value) {
                            name = value;
                          },

                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Nama wajib diisi.';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 12),

                        // PILIHAN PERAN
                        DropdownButtonFormField<String>(
                          initialValue: role,
                          isExpanded: true,

                          decoration: _inputDecoration(
                            'Peran pengguna',
                            Icons.shield_outlined,
                          ),

                          items: roles.map((item) {
                            return DropdownMenuItem(
                              value: item,
                              child: Text(_role(item)),
                            );
                          }).toList(),

                          onChanged: (value) {
                            if (value == null) return;

                            setDialogState(() {
                              role = value;
                            });
                          },
                        ),

                        const SizedBox(height: 8),

                        Text(
                          _roleDescription(role),

                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                            height: 1.4,
                          ),
                        ),

                        const SizedBox(height: 14),

                        // STATUS AKUN SAAT EDIT
                        if (isEdit)
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,

                            title: const Text(
                              'Akun aktif',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),

                            subtitle: const Text(
                              'Pengguna dapat masuk '
                              'ke PilarCare.',

                              style: TextStyle(fontSize: 11),
                            ),

                            value: active,

                            activeThumbColor: primaryColor,

                            onChanged: (value) {
                              setDialogState(() {
                                active = value;
                              });
                            },
                          ),

                        // PASSWORD AWAL SAAT CREATE
                        if (!isEdit) ...[
                          TextFormField(
                            obscureText: hidePassword,

                            autocorrect: false,
                            enableSuggestions: false,

                            decoration:
                                _inputDecoration(
                                  'Password awal',
                                  Icons.lock_outline,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    onPressed: () {
                                      setDialogState(() {
                                        hidePassword = !hidePassword;
                                      });
                                    },

                                    icon: Icon(
                                      hidePassword
                                          ? Icons.visibility_off
                                          : Icons.visibility,
                                    ),
                                  ),
                                ),

                            onChanged: (value) {
                              password = value;
                            },

                            validator: (value) {
                              if ((value ?? '').length < 10) {
                                return 'Minimal 10 karakter.';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 12),

                          TextFormField(
                            obscureText: true,

                            autocorrect: false,
                            enableSuggestions: false,

                            decoration: _inputDecoration(
                              'Konfirmasi password',
                              Icons.lock_outline,
                            ),

                            onChanged: (value) {
                              confirmPassword = value;
                            },

                            validator: (value) {
                              if (confirmPassword != password) {
                                return 'Password tidak sama.';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 10),

                          const Text(
                            'Sampaikan password kepada '
                            'pengguna melalui jalur aman.',

                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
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
                  if (!(formKey.currentState?.validate() ?? false)) {
                    return;
                  }

                  if (isEdit) {
                    final changes = <String, dynamic>{};

                    if (name.trim() != user['name']) {
                      changes['name'] = name.trim();
                    }

                    if (role != user['role']) {
                      changes['role'] = role;
                    }

                    if (active != user['is_active']) {
                      changes['is_active'] = active;
                    }

                    Navigator.pop(ctx, changes);
                  } else {
                    Navigator.pop(ctx, {
                      'email': email.trim(),
                      'name': name.trim(),
                      'role': role,
                      'password': password,
                    });
                  }
                }),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================
  // DESKRIPSI PERAN
  // ==========================================

  String _roleDescription(String role) {
    switch (role) {
      case 'owner':
        return 'Pemilik memiliki akses panel, '
            'inbox, dan analitik.';

      case 'admin':
        return 'Admin dapat mengakses panel, '
            'inbox, dan analitik.';

      case 'cs':
        return 'Petugas CS hanya dapat '
            'mengakses inbox.';

      case 'viewer':
        return 'Pemantau hanya dapat '
            'mengakses dasbor analitik.';

      default:
        return '';
    }
  }

  // ==========================================
  // FORM RESET PASSWORD
  // ==========================================

  Future<UserData?> _showPasswordForm(UserData user) async {
    final formKey = GlobalKey<FormState>();

    String password = '';
    String confirmation = '';
    bool hidePassword = true;

    return showDialog<UserData>(
      context: context,

      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text(
                'Reset password',

                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),

              content: SizedBox(
                width: double.maxFinite,

                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,

                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Text(
                          _text(user['name']),

                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          _text(user['email']),

                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),

                        const SizedBox(height: 16),

                        TextFormField(
                          obscureText: hidePassword,

                          autocorrect: false,
                          enableSuggestions: false,

                          decoration:
                              _inputDecoration(
                                'Password baru',
                                Icons.lock_outline,
                              ).copyWith(
                                suffixIcon: IconButton(
                                  onPressed: () {
                                    setDialogState(() {
                                      hidePassword = !hidePassword;
                                    });
                                  },

                                  icon: Icon(
                                    hidePassword
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                  ),
                                ),
                              ),

                          onChanged: (value) {
                            password = value;
                          },

                          validator: (value) {
                            if ((value ?? '').length < 10) {
                              return 'Minimal 10 karakter.';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 12),

                        TextFormField(
                          obscureText: true,

                          autocorrect: false,
                          enableSuggestions: false,

                          decoration: _inputDecoration(
                            'Konfirmasi password',
                            Icons.lock_outline,
                          ),

                          onChanged: (value) {
                            confirmation = value;
                          },

                          validator: (value) {
                            if (confirmation != password) {
                              return 'Password tidak sama.';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 14),

                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),

                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),

                          child: Text(
                            'Pengguna harus login ulang '
                            'setelah password diperbarui.',

                            style: TextStyle(
                              fontSize: 11,
                              height: 1.5,
                              color: Colors.orange.shade900,
                            ),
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

                _primaryButton('Reset password', () {
                  if (!(formKey.currentState?.validate() ?? false)) {
                    return;
                  }

                  Navigator.pop(ctx, {'new_password': password});
                }),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================
  // DIALOG KONFIRMASI
  // ==========================================

  Future<bool> _confirm({
    required String title,
    required String message,
    required String label,
    bool danger = false,
  }) async {
    final result = await showDialog<bool>(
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

            _primaryButton(
              label,
              () => Navigator.pop(ctx, true),
              danger: danger,
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // ==========================================
  // JALANKAN CRUD PENGGUNA
  // ==========================================

  Future<void> _manageUser(_UserAction action, {UserData? user}) async {
    if (!mounted || _busy || !_ready) return;

    if (action != _UserAction.create && (user == null || !_canManage(user))) {
      return;
    }

    final actor = UserData.from(_me!);

    setState(() => _processing = true);

    bool requestStarted = false;

    try {
      UserData? payload;

      switch (action) {
        // TAMBAH PENGGUNA
        case _UserAction.create:
          payload = await _showUserForm();

        // UBAH PENGGUNA
        case _UserAction.edit:
          payload = await _showUserForm(user: user);

        // RESET PASSWORD
        case _UserAction.password:
          payload = await _showPasswordForm(user!);

        // HAPUS PENGGUNA
        case _UserAction.delete:
          final confirmed = await _confirm(
            title: 'Hapus pengguna?',

            message:
                'Hapus pengguna ${user!['email']}?\n\n'
                'Akun tidak dapat digunakan untuk login. '
                'Jika ragu, nonaktifkan akun melalui '
                'menu Ubah.',

            label: 'Hapus',
            danger: true,
          );

          payload = confirmed ? <String, dynamic>{} : null;
      }

      if (!mounted || payload == null) return;

      // TIDAK MENGIRIM PATCH JIKA TIDAK ADA PERUBAHAN
      if (action == _UserAction.edit && payload.isEmpty) {
        _notify('Tidak ada perubahan.');
        return;
      }

      // KONFIRMASI PERUBAHAN HAK AKSES
      if (action == _UserAction.edit &&
          (payload.containsKey('role') || payload.containsKey('is_active'))) {
        final confirmed = await _confirm(
          title: 'Ubah hak akses?',

          message:
              'Perubahan peran atau status akun '
              'dapat memengaruhi akses pengguna '
              'ke fitur PilarCare.',

          label: 'Simpan perubahan',
        );

        if (!mounted || !confirmed) return;
      }

      // KONFIRMASI RESET PASSWORD
      if (action == _UserAction.password) {
        final confirmed = await _confirm(
          title: 'Konfirmasi reset password',

          message:
              'Password lama pengguna akan diganti. '
              'Pengguna harus login ulang menggunakan '
              'password baru.',

          label: 'Reset',
        );

        if (!mounted || !confirmed) return;
      }

      // ======================================
      // CEK ULANG IDENTITAS DAN DATA SERVER
      // ======================================

      await _fetchData();

      if (!mounted) return;

      if (_me?['id'] != actor['id'] ||
          _me?['tenant_id'] != actor['tenant_id'] ||
          _me?['role'] != actor['role']) {
        _notify(
          'Identitas atau hak akses telah berubah. '
          'Tindakan dibatalkan.',

          isError: true,
        );

        return;
      }

      final allowedRoles = PenggunaAksesService.allowedRoles(_me?['role']);

      if (payload.containsKey('role') &&
          !allowedRoles.contains(payload['role'])) {
        _notify(
          'Anda tidak memiliki izin untuk '
          'memberikan peran tersebut.',

          isError: true,
        );

        return;
      }

      // PASTIKAN TARGET PENGGUNA MASIH VALID
      if (user != null) {
        final matching = (_users ?? [])
            .where((item) => item['id'] == user['id'])
            .toList();

        if (matching.isEmpty || !_canManage(matching.first)) {
          _notify(
            'Pengguna tidak tersedia atau '
            'hak akses telah berubah.',

            isError: true,
          );

          return;
        }

        final latest = matching.first;

        final changed = [
          'name',
          'email',
          'role',
          'is_active',
          'tenant_id',
        ].any((key) => latest[key] != user[key]);

        if (changed) {
          _notify(
            'Data pengguna telah berubah di server. '
            'Silakan buka kembali pengguna.',

            isError: true,
          );

          return;
        }
      }

      // ======================================
      // KIRIM REQUEST KE BACKEND
      // ======================================

      String successMessage;

      requestStarted = true;

      switch (action) {
        case _UserAction.create:
          await PenggunaAksesService.createUser(
            email: payload['email'] as String,
            name: payload['name'] as String,
            role: payload['role'] as String,
            password: payload['password'] as String,
          );

          successMessage = 'Pengguna berhasil ditambahkan.';

        case _UserAction.edit:
          await PenggunaAksesService.updateUser(user!['id'] as int, payload);

          successMessage = 'Perubahan pengguna berhasil disimpan.';

        case _UserAction.password:
          await PenggunaAksesService.resetPassword(
            id: user!['id'] as int,

            newPassword: payload['new_password'] as String,
          );

          successMessage = 'Password berhasil diperbarui.';

        case _UserAction.delete:
          await PenggunaAksesService.deleteUser(user!['id'] as int);

          successMessage = 'Pengguna berhasil dihapus.';
      }

      if (!mounted) return;

      // ======================================
      // REFRESH SETELAH CRUD
      // ======================================

      try {
        await _fetchData();

        if (!mounted) return;

        if (action == _UserAction.create) {
          setState(() {
            _selectedRole = '';
            _selectedStatus = '';
          });
        }

        _notify(successMessage);
      } catch (error) {
        if (!mounted) return;

        setState(() {
          _users = null;

          _errorMessage = ConversationStore.describeError(error);
        });

        _notify(
          'Request berhasil, tetapi daftar terbaru '
          'belum dapat dimuat. Perbarui halaman.',

          isError: true,
        );
      }
    } catch (error) {
      if (!mounted) return;

      // JANGAN MENAMPILKAN DETAIL REQUEST
      // YANG MUNGKIN BERISI PASSWORD
      final containsPassword =
          action == _UserAction.create || action == _UserAction.password;

      final message = requestStarted && containsPassword
          ? 'Permintaan belum dapat dikonfirmasi. '
                'Periksa izin, validasi data, dan koneksi.'
          : ConversationStore.describeError(error);

      setState(() {
        _me = null;
        _users = null;
        _errorMessage = message;
      });

      _notify('$message Muat ulang data sebelum mencoba lagi.', isError: true);
    } finally {
      if (mounted) {
        setState(() => _processing = false);
      }
    }
  }

  // ==========================================
  // HELPER INPUT
  // ==========================================

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,

      prefixIcon: Icon(icon, color: primaryColor, size: 20),

      filled: true,
      fillColor: const Color(0xFFF8FAF9),

      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),

        borderSide: BorderSide(color: Colors.grey.shade300),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),

        borderSide: const BorderSide(color: primaryColor),
      ),
    );
  }

  // ==========================================
  // HELPER TOMBOL
  // ==========================================

  Widget _primaryButton(
    String label,
    VoidCallback? onPressed, {
    bool danger = false,
  }) {
    return ElevatedButton(
      onPressed: onPressed,

      style: ElevatedButton.styleFrom(
        backgroundColor: danger ? Colors.red.shade700 : primaryColor,

        foregroundColor: Colors.white,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),

      child: Text(label, style: const TextStyle(fontSize: 12)),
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
  // HELPER BADGE
  // ==========================================

  Widget _badge(String label, {Color color = primaryColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),

      child: Text(
        label,

        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  // ==========================================
  // BUILD HALAMAN UTAMA
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final users = _users ?? [];
    final filtered = _filteredUsers;

    final active = users.where((user) => user['is_active'] == true).length;

    return Column(
      children: [
        if (_busy)
          const LinearProgressIndicator(color: primaryColor, minHeight: 2),

        Expanded(
          child: RefreshIndicator(
            color: primaryColor,
            onRefresh: loadUsers,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              children: [
                if (_errorMessage != null) _buildError(),

                if (_users == null && _loading)
                  const Padding(
                    padding: EdgeInsets.all(30),

                    child: Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    ),
                  ),

                if (_users != null && _canAccess) ...[
                  // PERAN AKUN SENDIRI
                  _buildCurrentRole(),

                  const SizedBox(height: 12),

                  Text(
                    'Kelola akun dan hak akses pengguna '
                    'PilarCare. Password pengguna '
                    'tidak pernah ditampilkan.',

                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Colors.grey.shade600,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // RINGKASAN
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetric(
                          'Total pengguna',
                          users.length,
                          Icons.people_outline,
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: _buildMetric(
                          'Pengguna aktif',
                          active,
                          Icons.person_outline,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // PENCARIAN
                  TextField(
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },

                    textInputAction: TextInputAction.search,

                    decoration: _inputDecoration(
                      'Cari nama atau email',
                      Icons.search,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // FILTER PERAN DAN STATUS
                  _buildFilters(),

                  const SizedBox(height: 14),

                  // TOMBOL TAMBAH
                  SizedBox(
                    width: double.infinity,

                    child: ElevatedButton.icon(
                      onPressed: _busy || !_ready
                          ? null
                          : () => _manageUser(_UserAction.create),

                      icon: const Icon(Icons.person_add_alt_1, size: 18),

                      label: const Text('Tambah pengguna'),

                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,

                        minimumSize: const Size(0, 46),

                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // HEADER DAFTAR
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Daftar pengguna',

                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        '${filtered.length} pengguna',

                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),

                      IconButton(
                        tooltip: 'Perbarui data',

                        onPressed: _busy ? null : loadUsers,

                        icon: const Icon(Icons.refresh, color: primaryColor),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // DAFTAR PENGGUNA
                  if (filtered.isEmpty)
                    _buildEmpty()
                  else
                    ...filtered.map(_buildUserCard),

                  const SizedBox(height: 8),

                  _buildAccessInfo(),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // PERAN AKUN SENDIRI
  // ==========================================

  Widget _buildCurrentRole() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: const Color(0xFFE5F4F1),
        borderRadius: BorderRadius.circular(9),
      ),

      child: Row(
        children: [
          const Icon(
            Icons.verified_user_outlined,
            color: primaryColor,
            size: 23,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'Peran Anda: ${_role(_me?['role'])}',

                  style: const TextStyle(
                    color: primaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  _text(_me?['tenant_name']),

                  style: const TextStyle(color: primaryColor, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RINGKASAN METRIK
  // ==========================================

  Widget _buildMetric(String title, int value, IconData icon) {
    return _card(
      Padding(
        padding: const EdgeInsets.all(14),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Icon(icon, color: primaryColor, size: 22),

            const SizedBox(height: 10),

            Text(
              '$value',

              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              title,

              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // FILTER PERAN DAN STATUS
  // ==========================================

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final roleFilter = DropdownButtonFormField<String>(
          key: ValueKey('role-$_selectedRole'),

          initialValue: _selectedRole,
          isExpanded: true,

          decoration: _inputDecoration('Peran', Icons.filter_list),

          items: [
            const DropdownMenuItem(value: '', child: Text('Semua peran')),

            ...PenggunaAksesService.allRoles.map(
              (role) => DropdownMenuItem(value: role, child: Text(_role(role))),
            ),
          ],

          onChanged: (value) {
            if (value == null) return;

            setState(() {
              _selectedRole = value;
            });
          },
        );

        final statusFilter = DropdownButtonFormField<String>(
          key: ValueKey('status-$_selectedStatus'),

          initialValue: _selectedStatus,
          isExpanded: true,

          decoration: _inputDecoration('Status', Icons.filter_alt_outlined),

          items: const [
            DropdownMenuItem(value: '', child: Text('Semua status')),

            DropdownMenuItem(value: 'true', child: Text('Aktif')),

            DropdownMenuItem(value: 'false', child: Text('Nonaktif')),
          ],

          onChanged: (value) {
            if (value == null) return;

            setState(() {
              _selectedStatus = value;
            });
          },
        );

        if (constraints.maxWidth < 420) {
          return Column(
            children: [roleFilter, const SizedBox(height: 10), statusFilter],
          );
        }

        return Row(
          children: [
            Expanded(child: roleFilter),

            const SizedBox(width: 10),

            Expanded(child: statusFilter),
          ],
        );
      },
    );
  }

  // ==========================================
  // CARD PENGGUNA
  // ==========================================

  Widget _buildUserCard(UserData user) {
    final name = _text(user['name']);
    final email = _text(user['email']);

    final isMe = _isMe(user);
    final active = user['is_active'] == true;

    final canManage = _canManage(user);

    return _card(
      InkWell(
        borderRadius: BorderRadius.circular(10),

        onTap: _busy ? null : () => _showUserDetail(user),

        child: Padding(
          padding: const EdgeInsets.all(14),

          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              CircleAvatar(
                radius: 22,

                backgroundColor: const Color(0xFFE5F4F1),

                child: Text(
                  _initial(name),

                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      isMe ? '$name (Anda)' : name,

                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      email,

                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),

                    const SizedBox(height: 9),

                    Wrap(
                      spacing: 6,
                      runSpacing: 6,

                      children: [
                        _badge(_role(user['role'])),

                        _badge(
                          active ? 'Aktif' : 'Nonaktif',

                          color: active ? primaryColor : Colors.red.shade700,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (canManage)
                PopupMenuButton<_UserAction>(
                  enabled: !_busy,

                  tooltip: 'Kelola pengguna',

                  icon: const Icon(Icons.more_vert),

                  onSelected: (action) {
                    _manageUser(action, user: user);
                  },

                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _UserAction.edit,

                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),

                          SizedBox(width: 10),

                          Text('Ubah pengguna'),
                        ],
                      ),
                    ),

                    PopupMenuItem(
                      value: _UserAction.password,

                      child: Row(
                        children: [
                          Icon(Icons.key_outlined, size: 18),

                          SizedBox(width: 10),

                          Text('Reset password'),
                        ],
                      ),
                    ),

                    PopupMenuDivider(),

                    PopupMenuItem(
                      value: _UserAction.delete,

                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 18,
                          ),

                          SizedBox(width: 10),

                          Text(
                            'Hapus pengguna',

                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else
                IconButton(
                  tooltip: 'Akun terlindungi',

                  onPressed: _busy ? null : () => _showUserDetail(user),

                  icon: const Icon(
                    Icons.lock_outline,
                    color: Colors.grey,
                    size: 19,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DETAIL PENGGUNA
  // ==========================================

  Future<void> _showUserDetail(UserData user) async {
    if (!mounted || _busy || !_ready) return;

    await showDialog<void>(
      context: context,

      builder: (ctx) {
        return AlertDialog(
          title: const Text('Detail pengguna'),

          content: SizedBox(
            width: double.maxFinite,

            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 30,

                      backgroundColor: const Color(0xFFE5F4F1),

                      child: Text(
                        _initial(_text(user['name'])),

                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  _detailRow('Nama', _text(user['name'])),

                  _detailRow('Email', _text(user['email'])),

                  _detailRow('Peran', _role(user['role'])),

                  _detailRow(
                    'Status',

                    PenggunaAksesService.statusLabel(user['is_active']),
                  ),

                  _detailRow('ID pengguna', _text(user['id'])),

                  if (_isMe(user))
                    const Text(
                      'Akun Anda dilindungi dari perubahan '
                      'hak akses, penghapusan, dan reset '
                      'password melalui halaman ini.',

                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                        height: 1.5,
                      ),
                    )
                  else if (!_canManage(user))
                    const Text(
                      'Anda tidak dapat mengelola '
                      'akun ini melalui halaman mobile.',

                      style: TextStyle(fontSize: 11, color: Colors.grey),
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
          ],
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            label,

            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),

          const SizedBox(height: 4),

          SelectableText(
            value,

            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget _buildEmpty() {
    return _card(
      Padding(
        padding: const EdgeInsets.all(25),

        child: Center(
          child: Column(
            children: [
              const Icon(Icons.people_outline, color: Colors.grey, size: 32),

              const SizedBox(height: 10),

              Text(
                _searchQuery.trim().isEmpty &&
                        _selectedRole.isEmpty &&
                        _selectedStatus.isEmpty
                    ? 'Belum ada pengguna.'
                    : 'Pengguna tidak ditemukan.',

                textAlign: TextAlign.center,

                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // INFORMASI HAK AKSES
  // ==========================================

  Widget _buildAccessInfo() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F3),
        borderRadius: BorderRadius.circular(8),
      ),

      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.info_outline, color: primaryColor, size: 18),

          SizedBox(width: 8),

          Expanded(
            child: Text(
              'Pengelolaan pengguna mengikuti hak akses '
              'akun. Akun sendiri dilindungi dari '
              'perubahan melalui halaman ini.',

              style: TextStyle(fontSize: 11, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  Widget _buildError() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 12),

      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'Terjadi kendala',

            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
          ),

          const SizedBox(height: 8),

          Text(
            _errorMessage ?? '',

            style: const TextStyle(fontSize: 12, color: Colors.red),
          ),

          TextButton(
            onPressed: _busy ? null : loadUsers,
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
