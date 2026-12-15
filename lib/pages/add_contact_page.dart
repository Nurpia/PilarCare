import 'package:flutter/material.dart';

import 'conversation_store.dart';

class AddContactPage extends StatefulWidget {
  const AddContactPage({super.key});

  @override
  State<AddContactPage> createState() => _AddContactPageState();
}

class _AddContactPageState extends State<AddContactPage> {
  static const Color primaryGreen = Color(0xFF0C927C);

  final _formKey = GlobalKey<FormState>();

  final TextEditingController _phoneController = TextEditingController();

  final TextEditingController _nameController = TextEditingController();

  final TextEditingController _purposeController = TextEditingController();

  final ConversationStore store = ConversationStore.instance;

  @override
  void dispose() {
    _phoneController.dispose();
    _nameController.dispose();
    _purposeController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD0D5DD)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD0D5DD)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryGreen, width: 1.5),
      ),
    );
  }

  void _saveContact() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final phone = _phoneController.text.trim();

    // Periksa nomor yang sudah terdaftar.
    if (store.findById(phone) != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nomor WhatsApp sudah terdaftar')),
      );
      return;
    }

    store.addConversation(
      phone: phone,
      name: _nameController.text.trim().isEmpty
          ? 'Belum tersedia'
          : _nameController.text.trim(),
      company: _nameController.text.trim(),
      purpose: _purposeController.text.trim(),
      message: 'Kontak baru ditambahkan',
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kontak berhasil ditambahkan')),
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,

        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF344054)),
          onPressed: () => Navigator.pop(context),
        ),

        title: const Text(
          'Tambah Kontak',
          style: TextStyle(
            color: Color(0xFF344054),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(
        child: Form(
          key: _formKey,

          child: ListView(
            padding: const EdgeInsets.all(16),

            children: [
              const Text(
                'Tambahkan kontak WhatsApp baru agar percakapan dapat dikelola melalui PilarCare.',
                style: TextStyle(fontSize: 13, color: Color(0xFF667085)),
              ),

              const SizedBox(height: 22),

              // NOMOR WHATSAPP
              const Text(
                'Nomor WhatsApp',
                style: TextStyle(fontSize: 12, color: Color(0xFF667085)),
              ),

              const SizedBox(height: 6),

              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,

                decoration: _decoration('Contoh: 6281234567890'),

                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nomor WhatsApp wajib diisi';
                  }

                  if (!RegExp(r'^[0-9]+$').hasMatch(value.trim())) {
                    return 'Masukkan nomor hanya dengan angka';
                  }

                  if (value.trim().length < 8) {
                    return 'Nomor WhatsApp tidak valid';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 16),

              // NAMA INSTANSI
              const Text(
                'Nama instansi atau perusahaan (opsional)',
                style: TextStyle(fontSize: 12, color: Color(0xFF667085)),
              ),

              const SizedBox(height: 6),

              TextFormField(
                controller: _nameController,

                decoration: _decoration('Masukkan nama kontak'),
              ),

              const SizedBox(height: 16),

              // JENIS TUJUAN
              const Text(
                'Jenis tujuan',
                style: TextStyle(fontSize: 12, color: Color(0xFF667085)),
              ),

              const SizedBox(height: 6),

              TextFormField(
                controller: _purposeController,

                decoration: _decoration('Contoh: Pasien, Klinik, Mitra'),
              ),

              const SizedBox(height: 28),

              // TOMBOL
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },

                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF344054),
                        side: const BorderSide(color: Color(0xFFE1E6EA)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),

                      child: const Text('Batal'),
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saveContact,

                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),

                      child: const Text('Simpan Kontak'),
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
