import 'package:flutter/material.dart';

import 'splash_page.dart';
import 'login_page.dart';
import 'pages/inbox_page.dart';
import 'pages/dashboard_page.dart';
import 'services/auth_service.dart';

// ADMIN PAGES
import 'admin/hari_ini.dart';
import 'admin/assisten_ai.dart';
import 'admin/prospek_perusahaan.dart';
import 'admin/peluang.dart';
import 'admin/pelanggan_dan_pendapatan.dart';
import 'admin/kampanye.dart';
import 'admin/laporan_penjualan.dart';
import 'admin/produk_harga.dart';
import 'admin/info_perusahaan.dart';
import 'admin/koneksi_whatsapp.dart';
import 'admin/pengguna_akses.dart';
import 'admin/profil.dart';

const Color appPrimaryColor = Color(0xFF078F7A);
const Color appBackgroundColor = Color(0xFFF4F8F7);

void main() {
  runApp(const PilarCareApp());
}

class PilarCareApp extends StatelessWidget {
  const PilarCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PilarCare',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: appBackgroundColor,
        colorScheme: ColorScheme.fromSeed(seedColor: appPrimaryColor),
        fontFamily: 'Arial',
      ),
      home: const SplashPage(),
      routes: {
        '/login': (context) => const LoginPage(),
        '/main': (context) => const MainNavigationPage(),
        '/admin': (context) => const PilarCareHome(),
      },
    );
  }
}

// ==================================================
// NAVIGASI UTAMA
// ==================================================

class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  @override
  State<MainNavigationPage> createState() => _MainNavigationPageState();
}

class _MainNavigationPageState extends State<MainNavigationPage> {
  int selectedIndex = 0;

  void switchBottomTab(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      const InboxPage(),
      const DashboardPage(),
      PilarCareHome(onNavigateBottomNav: switchBottomTab),
    ];

    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        onTap: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: appPrimaryColor,
        unselectedItemColor: Colors.grey,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.forum_outlined),
            activeIcon: Icon(Icons.forum),
            label: 'Inbox',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Dasbor',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people_outline),
            activeIcon: Icon(Icons.people),
            label: 'Admin',
          ),
        ],
      ),
    );
  }
}

// ==================================================
// HALAMAN ADMIN
// ==================================================

class PilarCareHome extends StatefulWidget {
  final Function(int bottomIndex)? onNavigateBottomNav;
  const PilarCareHome({super.key, this.onNavigateBottomNav});

  @override
  State<PilarCareHome> createState() => _PilarCareHomeState();
}

class _PilarCareHomeState extends State<PilarCareHome> {
  String selectedMenu = 'Hari Ini';

  final List<String> hariIniMenus = ['Hari Ini', 'Tanya Asisten AI'];

  final List<String> penjualanMenus = [
    'Prospek',
    'Peluang',
    'Pelanggan & pendapatan',
    'Kampanye',
  ];

  final List<String> laporanPenjualanMenus = ['Laporan penjualan'];

  final List<String> sumberJawabanMenus = ['Produk & harga', 'Info perusahaan'];

  final List<String> pengaturanMenus = ['Koneksi WhatsApp', 'Pengguna & akses'];

  void navigateMenu(String menuTitle) {
    setState(() {
      selectedMenu = menuTitle;
    });
  }

  Widget getSelectedPage() {
    switch (selectedMenu) {
      case 'Hari Ini':
        return HariIniPage(
          onNavigateMenu: navigateMenu,
          onNavigateBottomNav: widget.onNavigateBottomNav,
        );

      case 'Tanya Asisten AI':
        return const TanyaAsistenAIPage();

      case 'Prospek':
        return const ProspekPage();

      case 'Peluang':
        return const PeluangPage();

      case 'Pelanggan & pendapatan':
        return const PendapatanPage();

      case 'Kampanye':
        return const KampanyePage();

      case 'Laporan penjualan':
        return const LaporanPenjualanPage();

      case 'Produk & harga':
        return const ProdukHargaPage();

      case 'Info perusahaan':
        return const InfoPerusahaanPage();

      case 'Koneksi WhatsApp':
        return const KoneksiWhatsAppPage();

      case 'Pengguna & akses':
        return const PenggunaAksesPage();

      case 'Profil':
        return const ProfilPage();

      default:
        return GeneralPage(title: selectedMenu);
    }
  }

  void selectMenu(String title) {
    if (title == 'Keluar') {
      _showLogoutDialog();
      return;
    }

    setState(() {
      selectedMenu = title;
    });

    Navigator.pop(context);
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Konfirmasi Keluar'),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari akun PilarCare?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await AuthService().logout();
              if (!mounted) return;
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/login',
                (route) => false,
              );
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  Widget drawerItem(String title, IconData icon) {
    final bool isActive = selectedMenu == title;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFFE5F4F1) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        dense: true,
        leading: Icon(
          icon,
          size: 20,
          color: isActive ? appPrimaryColor : Colors.grey.shade700,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            color: isActive ? appPrimaryColor : const Color(0xFF333333),
          ),
        ),
        onTap: () => selectMenu(title),
      ),
    );
  }

  Widget drawerSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 16, 15, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget buildAdminDrawer() {
    return Drawer(
      width: 270,
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 15, 16),
              child: Row(
                children: [
                  SizedBox(
                    width: 27,
                    height: 27,
                    child: CustomPaint(
                      painter: InboxPlusLogoPainter(
                        color: const Color(0xFF0C927C),
                      ),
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
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  drawerSectionTitle('HARI INI'),
                  ...hariIniMenus.map(
                    (menu) => drawerItem(menu, getMenuIcon(menu)),
                  ),
                  drawerSectionTitle('PENJUALAN'),
                  ...penjualanMenus.map(
                    (menu) => drawerItem(menu, getMenuIcon(menu)),
                  ),
                  drawerSectionTitle('LAPORAN PENJUALAN'),
                  ...laporanPenjualanMenus.map(
                    (menu) => drawerItem(menu, getMenuIcon(menu)),
                  ),
                  drawerSectionTitle('SUMBER JAWABAN'),
                  ...sumberJawabanMenus.map(
                    (menu) => drawerItem(menu, getMenuIcon(menu)),
                  ),
                  drawerSectionTitle('PENGATURAN'),
                  ...pengaturanMenus.map(
                    (menu) => drawerItem(menu, getMenuIcon(menu)),
                  ),
                  const Divider(height: 24),
                  drawerItem('Profil', Icons.person_outline),
                  drawerItem('Keluar', Icons.logout),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData getMenuIcon(String menu) {
    switch (menu) {
      case 'Hari Ini':
        return Icons.today_outlined;
      case 'Tanya Asisten AI':
        return Icons.smart_toy_outlined;
      case 'Prospek':
        return Icons.people_outline;
      case 'Peluang':
        return Icons.handshake_outlined;
      case 'Pelanggan & pendapatan':
        return Icons.account_balance_wallet_outlined;
      case 'Kampanye':
        return Icons.campaign_outlined;
      case 'Laporan penjualan':
        return Icons.bar_chart_outlined;
      case 'Produk & harga':
        return Icons.inventory_2_outlined;
      case 'Info perusahaan':
        return Icons.business_outlined;
      case 'Koneksi WhatsApp':
        return Icons.chat_outlined;
      case 'Pengguna & akses':
        return Icons.manage_accounts_outlined;
      case 'Profil':
        return Icons.person_outline;
      case 'Keluar':
        return Icons.logout;
      default:
        return Icons.circle_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: appBackgroundColor,
      drawer: buildAdminDrawer(),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Buka menu Admin',
            icon: const Icon(Icons.menu, color: Color(0xFF252525)),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Text(
          selectedMenu,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF252525),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Tambah',
            onPressed: () {},
            icon: const Icon(Icons.add_circle_outline, color: appPrimaryColor),
          ),
          GestureDetector(
            onTap: () {
              setState(() {
                selectedMenu = 'Profil';
              });
            },
            child: const Padding(
              padding: EdgeInsets.only(right: 16, left: 5),
              child: CircleAvatar(
                radius: 17,
                backgroundColor: appPrimaryColor,
                child: Text(
                  'SY',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Container(
          width: double.infinity,
          color: appBackgroundColor,
          child: getSelectedPage(),
        ),
      ),
    );
  }
}

// ==================================================
// HALAMAN SEMENTARA MENU ADMIN
// ==================================================

class GeneralPage extends StatelessWidget {
  final String title;

  const GeneralPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              color: Color(0xFF252525),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Halaman $title PilarCare',
            style: const TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
