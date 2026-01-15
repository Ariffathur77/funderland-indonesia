import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';

import 'package:funderland_indonesia/screens/content/dashboard_content.dart';
import 'package:funderland_indonesia/screens/content/device_content.dart';
import 'package:funderland_indonesia/screens/content/event/kategori_event_content.dart';
import 'package:funderland_indonesia/screens/content/event/lokasi_event_content.dart';
import 'package:funderland_indonesia/screens/content/event/management_event_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_perKasir_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_perShift_content.dart';
import 'package:funderland_indonesia/screens/content/pengguna/hak_akses_content.dart';
import 'package:funderland_indonesia/screens/content/pengguna/level_akses_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/penjualan_tiket_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/riwayat_penjualan_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_penjualan_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_rekap_content.dart';
import 'package:funderland_indonesia/screens/content/pengaturan_content.dart';
import 'package:funderland_indonesia/screens/content/ganti_password_content.dart';
import 'package:funderland_indonesia/screens/content/term_content.dart';

import 'package:funderland_indonesia/screens/home/hoverMenu/hoverMenu.dart';
import 'package:funderland_indonesia/screens/home/menu/dashboard_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/device_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/event_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/ganti_password_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/laporan_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/logout_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/pengaturan_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/pengguna_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/term_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/transaksi_tile.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String selectedMenu = "";
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _isDesktopPlatform() {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  void changeMenu(String menu) {
    setState(() => selectedMenu = menu);

    // close drawer kalau sedang terbuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scaffoldKey.currentState?.isDrawerOpen == true) {
        Navigator.of(context).pop();
      }
    });
  }

  void _logout(BuildContext scaffoldContext) {
    showDialog(
      context: scaffoldContext,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text("Konfirmasi Logout"),
          content: const Text("Apakah Anda yakin ingin keluar?"),
          actions: <Widget>[
            TextButton(
              child: const Text("Batal"),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                "Logout",
                style: TextStyle(color: Colors.white),
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                context.read<AuthBloc>().add(LogoutRequested());
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildContent() {
    switch (selectedMenu) {
      case 'Dashboard':
        return const DashboardContent();
      case 'Kategori Event':
        return const KategoriEventContent();
      case 'Lokasi Event':
        return const LokasiEventContent();
      case 'Management Event':
        return const ManagementEventContent();
      case 'Penjualan Tiket':
        return const PenjualanTiketContent();
      case 'Riwayat Penjualan':
        return const RiwayatPenjualanContent();
      case 'Laporan Penjualan':
        return const LaporanPenjualanContent();
      case 'Laporan Per Shift':
        return const LaporanPerShiftContent();
      case 'Laporan Rekap':
        return const LaporanRekapContent();
      case 'Laporan Per Kasir':
        return const LaporanPerKasirContent();
      case 'Level Akses':
        return const LevelAksesContent();
      case 'Hak Akses':
        return HakAksesContent();
      case 'Pengaturan':
        return const PengaturanContent();
      case 'Device':
        return const DeviceContent();
      case 'Ganti password':
        return const GantiPasswordContent();
      case 'Term & Condition':
        return const TermAndConditionContent();
      default:
        return Center(child: Text("Menu Tidak Ditemukan: $selectedMenu"));
    }
  }

  Widget _buildDrawerContent(User user) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.orange.shade400, Colors.orange.shade600],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  child: CachedNetworkImage(
                    imageUrl: Gambar.logo,
                    height: 40,
                    placeholder: (context, url) =>
                        const CircularProgressIndicator(),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user.role.name == 'Super Admin' ? 'Super Admin' : user.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user.email,
                  style: TextStyle(
                    // ignore: deprecated_member_use
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              // kasir: menu transaksi saja
              if (user.role.name.toLowerCase() == 'kasir')
                TransaksiTile(
                  selectedMenu: selectedMenu,
                  onSelect: (menu) => changeMenu(menu),
                )
              else ...[
                if (user.hasPermission('dashboard:view'))
                  DashboardTile(
                    isSelected: selectedMenu == "Dashboard",
                    onTap: () => changeMenu("Dashboard"),
                  ),
                if (user.hasPermission('event:manage') ||
                    user.hasPermission('event_category:manage') ||
                    user.hasPermission('event_location:manage'))
                  EventTile(
                    selectedMenu: selectedMenu,
                    onSelect: (menu) => changeMenu(menu),
                  ),
                if (user.hasPermission('transaction:create') ||
                    user.hasPermission('transaction:read'))
                  TransaksiTile(
                    selectedMenu: selectedMenu,
                    onSelect: (menu) => changeMenu(menu),
                  ),
                if (user.hasPermission('report:view'))
                  LaporanTile(
                    selectedMenu: selectedMenu,
                    onSelect: (menu) => changeMenu(menu),
                  ),
                if (user.hasPermission('user:manage') ||
                    user.hasPermission('role:manage'))
                  PenggunaTile(
                    selectedMenu: selectedMenu,
                    onSelect: (menu) => changeMenu(menu),
                  ),
                if (user.hasPermission('device:manage'))
                  DeviceTile(
                    isSelected: selectedMenu == "Device",
                    onTap: () => changeMenu("Device"),
                  ),
              ],
              const Divider(height: 24, thickness: 1),
              PengaturanTile(
                isSelected: selectedMenu == "Pengaturan",
                onTap: () => changeMenu("Pengaturan"),
              ),
              GantiPasswordTile(
                isSelected: selectedMenu == "Ganti password",
                onTap: () => changeMenu("Ganti password"),
              ),
              TermTile(
                isSelected: selectedMenu == "Term & Condition",
                onTap: () => changeMenu("Term & Condition"),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        LogoutTile(onTap: () => _logout(context)),
        const SizedBox(height: 8),
      ],
    );
  }

  String _pickDefaultMenu(User user) {
    if (user.role.name.toLowerCase() == 'kasir') {
      return "Penjualan Tiket";
    }

    if (user.hasPermission('dashboard:view')) return "Dashboard";
    if (user.hasPermission('report:view')) return "Laporan Penjualan";
    if (user.hasPermission('transaction:create') ||
        user.hasPermission('transaction:read'))
      return "Penjualan Tiket";
    if (user.hasPermission('event:manage') ||
        user.hasPermission('event_category:manage') ||
        user.hasPermission('event_location:manage'))
      return "Management Event";
    if (user.hasPermission('user:manage') ||
        user.hasPermission('role:manage')) {
      return "Hak Akses";
    }
    if (user.hasPermission('device:manage')) return "Device";

    return "Dashboard";
  }

  void _ensureDefaultMenu(User user) {
    if (selectedMenu.isNotEmpty) return;

    final next = _pickDefaultMenu(user);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (selectedMenu.isEmpty) {
        setState(() => selectedMenu = next);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;

    // ✅ HomePage hanya valid kalau AuthAuthenticated
    if (authState is! AuthAuthenticated) {
      return const LoginPage();
    }

    final user = authState.user;
    _ensureDefaultMenu(user);

    final screenWidth = MediaQuery.of(context).size.width;

    // Breakpoints
    final bool isMobile = screenWidth < 768;
    final bool isTablet = screenWidth >= 768 && screenWidth < 1200;

    // Desktop "lega" (menu atas HoverMenu)
    final bool isDesktopWide = screenWidth >= 1200;
    final bool isLargeDesktop = screenWidth >= 1600;

    // ✅ Desktop/Web tapi window dikecilkan -> pakai drawer
    final bool isCompactDesktop = _isDesktopPlatform() && screenWidth < 1200;

    // ✅ Drawer digunakan di: mobile, tablet, compact desktop
    final bool showDrawerMenu = isMobile || isTablet || isCompactDesktop;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        automaticallyImplyLeading:
            showDrawerMenu, // ✅ hamburger muncul kalau drawer aktif
        backgroundColor: Colors.white,
        elevation: isMobile ? 1 : 2,
        // ignore: deprecated_member_use
        shadowColor: Colors.grey.withOpacity(0.3),
        centerTitle: isMobile,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(isMobile ? 6 : 8),
              child: CachedNetworkImage(
                imageUrl: Gambar.logo,
                height: isMobile ? 32 : 40,
                placeholder: (context, url) =>
                    const CircularProgressIndicator(),
                errorWidget: (context, url, error) => const Icon(Icons.error),
              ),
            ),
            SizedBox(width: isMobile ? 8 : 12),
          ],
        ),

        // ✅ Kalau desktop lebar, tampilkan HoverMenu
        // ✅ Kalau desktop dikecilkan, HoverMenu hilang tapi diganti drawer (jadi menu tidak hilang)
        actions: isDesktopWide
            ? [
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        HoverMenu(
                          selectedMenu: selectedMenu,
                          onMenuSelected: changeMenu,
                          userRole: user.role.name,
                        ),
                      ],
                    ),
                  ),
                ),
                if (user.hasPermission('transaction:create'))
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    child: ElevatedButton.icon(
                      onPressed: () => changeMenu('Penjualan Tiket'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(
                          horizontal: isLargeDesktop ? 16 : 12,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                      ),
                      icon: const Icon(Icons.add_shopping_cart, size: 18),
                      label: Text(
                        isLargeDesktop ? "Beli Tiket" : "Tiket",
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                Container(
                  margin: const EdgeInsets.only(right: 16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.power_settings_new, size: 20),
                    onPressed: () => _logout(context),
                    tooltip: 'Logout',
                    color: Colors.red.shade700,
                    padding: const EdgeInsets.all(8),
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                  ),
                ),
              ]
            : [
                // mobile/tablet/compact desktop
                if (user.hasPermission('transaction:create'))
                  IconButton(
                    icon: const Icon(Icons.add_shopping_cart),
                    onPressed: () => changeMenu('Penjualan Tiket'),
                    tooltip: 'Beli Tiket',
                    color: Colors.orange,
                  ),
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.power_settings_new, size: 20),
                    onPressed: () => _logout(context),
                    tooltip: 'Logout',
                    color: Colors.red.shade700,
                  ),
                ),
              ],

        iconTheme: const IconThemeData(color: Colors.black),
      ),

      // ✅ Drawer aktif juga untuk desktop yang dikecilkan
      drawer: showDrawerMenu
          ? Drawer(
              width: isMobile
                  ? MediaQuery.of(context).size.width * 0.75
                  : MediaQuery.of(context).size.width * 0.5,
              child: _buildDrawerContent(user),
            )
          : null,

      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 8 : (isTablet ? 12 : 16)),
          child: _buildContent(),
        ),
      ),
    );
  }
}
