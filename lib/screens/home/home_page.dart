import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/assets/images/gambar.dart';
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
  String selectedMenu = ""; // Initialize with empty string
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    // Default menu will be set in build method based on user permissions
  }

  void changeMenu(String menu) {
    setState(() => selectedMenu = menu);
    // Tutup drawer lewat ScaffoldMessenger
    if (ScaffoldMessenger.of(context).mounted &&
        Scaffold.maybeOf(context)?.isDrawerOpen == true) {
      Navigator.of(context).pop();
    }
  }

  void _logout(BuildContext scaffoldContext) {
    // Tampilkan dialog konfirmasi sebelum logout
    showDialog(
      context: scaffoldContext,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text("Konfirmasi Logout"),
          content: const Text("Apakah Anda yakin ingin keluar?"),
          actions: <Widget>[
            TextButton(
              child: const Text("Batal"),
              onPressed: () {
                Navigator.of(dialogContext).pop(); // Tutup dialog
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                "Logout",
                style: TextStyle(color: Colors.white),
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop(); // Tutup dialog
                context.read<AuthBloc>().add(
                  LogoutRequested(),
                ); // Kirim event logout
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

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;

    // 2. Pastikan state adalah authenticated (termasuk password change states)
    if (authState is! AuthAuthenticated &&
        authState is! AuthPasswordChangeSuccess &&
        authState is! AuthPasswordChangeFailure) {
      // Baris ini seharusnya tidak pernah tercapai karena 'gatekeeper' di main.dart,
      // tapi ini adalah pengaman jika terjadi state yang tidak terduga.
      return const LoginPage();
    }

    // 3. Extract user data based on state type
    User? user;
    if (authState is AuthAuthenticated) {
      user = authState.user;
    } else if (authState is AuthPasswordChangeSuccess) {
      user = authState.user;
    } else if (authState is AuthPasswordChangeFailure) {
      user = authState.user;
    }

    // If no user data available, go to login
    if (user == null) {
      return const LoginPage();
    }

    // 4. Set default menu based on user permissions
    if (selectedMenu.isEmpty) {
      if (user.hasPermission('dashboard:view')) {
        selectedMenu = "Dashboard";
      } else if (user.hasPermission('report:view')) {
        selectedMenu =
            "Laporan Penjualan"; // Default to reports for users with report access
      } else if (user.hasPermission('transaction:create') ||
          user.hasPermission('transaction:read')) {
        selectedMenu = "Penjualan Tiket";
      } else if (user.hasPermission('event:manage') ||
          user.hasPermission('event_category:manage') ||
          user.hasPermission('event_location:manage')) {
        selectedMenu = "Management Event";
      } else if (user.hasPermission('user:manage') ||
          user.hasPermission('role:manage')) {
        selectedMenu = "Hak Akses";
      } else if (user.hasPermission('device:manage')) {
        selectedMenu = "Device";
      } else {
        selectedMenu = "Dashboard"; // Fallback
      }
    }

    final bool isDesktop = MediaQuery.of(context).size.width >= 1199;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: !isDesktop,
        title: Image.network(
          Gambar.background,
          height: 30,
          errorBuilder: (c, e, s) => const Text(
            "FUNDERLAND",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        actions: isDesktop
            ? [
                HoverMenu(
                  selectedMenu: selectedMenu,
                  onMenuSelected: changeMenu,
                ),
                if (user.hasPermission('transaction:create'))
                  ElevatedButton(
                    onPressed: () => changeMenu('Penjualan Tiket'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text("Beli Tiket"),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.power_settings_new),
                  onPressed: () => _logout(context),
                  tooltip: 'Logout',
                  color: Colors.red.shade700,
                ),
                const SizedBox(width: 16),
              ]
            : null,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      drawer: !isDesktop
          ? Drawer(
              width: MediaQuery.of(context).size.width * 0.7,
              child: Column(
                children: [
                  DrawerHeader(
                    decoration: const BoxDecoration(color: Colors.white),
                    child: Center(
                      child: Image.network(
                        Gambar.background,
                        height: 40,
                        errorBuilder: (context, error, stackTrace) =>
                            const Text(
                              "FUNDERLAND",
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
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
                ],
              ),
            )
          : null,
      body: _buildContent(),
    );
  }
}
