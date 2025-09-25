import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/assets/images/gambar.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:funderland_indonesia/screens/content/dashboard_content.dart';
import 'package:funderland_indonesia/screens/content/device_content.dart';
import 'package:funderland_indonesia/screens/content/event/kategori_event_content.dart';
import 'package:funderland_indonesia/screens/content/event/lokasi_event_content.dart';
import 'package:funderland_indonesia/screens/content/event/management_event_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_perKasir_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_perShift_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/penjualan_tiket_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/riwayat_penjualan_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_penjualan_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_rekap_content.dart';
import 'package:funderland_indonesia/screens/content/pengguna/level_akses_content.dart';
import 'package:funderland_indonesia/screens/content/pengguna/hak_akses_content.dart';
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
import 'package:funderland_indonesia/screens/home/menu/pengguna_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/term_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/transaksi_tile.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String selectedMenu = "Dashboard";

  void changeMenu(String menu, {bool fromDrawer = false}) {
    setState(() => selectedMenu = menu);
    if (fromDrawer && mounted) {
      Navigator.pop(context);
    }
  }

  void _logout() {
    context.read<AuthBloc>().add(LogoutButtonPressed());
  }

  // ✅ FUNGSI KUNCI UNTUK MENGGANTI HALAMAN DENGAN BENAR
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
        return const HakAksesContent();
      case 'Pengaturan':
        return const PengaturanContent();
      case 'Device':
        return const DeviceContent();
      case 'Ganti password': // 'p' kecil sesuai menu Anda
        return const GantiPasswordContent();
      case 'Term & Condition':
        return const TermAndConditionContent();
      default:
        return Center(child: Text("Menu Tidak Ditemukan: $selectedMenu"));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthOperationSuccess) {
          final snackBarContent = AwesomeSnackbarContent(
            title: 'Logout Berhasil',
            message: 'Anda telah berhasil keluar. Sampai jumpa lagi 👋🏻',
            contentType: ContentType.success,
          );

          final snackBar = SnackBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            content: snackBarContent,
          );

          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(snackBar);

          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const LoginPage()),
                (route) => false,
              );
            }
          });
        }
      },
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool isDesktop = constraints.maxWidth >= 1199;
          return Scaffold(
            backgroundColor: Colors.grey[100],
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              centerTitle: !isDesktop,
              title: Image.network(Gambar.background, height: 30),
              actions: isDesktop
                  ? [
                      HoverMenu(
                        // Ganti nama ini jika nama file Anda hoverMenuBar.dart
                        selectedMenu: selectedMenu,
                        onMenuSelected: changeMenu,
                      ),
                      ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text("Beli Tiket"),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.power_settings_new),
                        onPressed: _logout,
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
                              DashboardTile(
                                isSelected: selectedMenu == "Dashboard",
                                onTap: () => changeMenu("Dashboard"),
                              ),
                              EventTile(
                                selectedMenu: selectedMenu,
                                onSelect: changeMenu,
                              ),
                              TransaksiTile(
                                selectedMenu: selectedMenu,
                                onSelect: changeMenu,
                              ),
                              LaporanTile(
                                selectedMenu: selectedMenu,
                                onSelect: changeMenu,
                              ),
                              PenggunaTile(
                                selectedMenu: selectedMenu,
                                onSelect: changeMenu,
                              ),
                              DeviceTile(
                                isSelected: selectedMenu == "Device",
                                onTap: () => changeMenu("Device"),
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
                        LogoutTile(
                          onTap: () {
                            context.read<AuthBloc>().add(LogoutButtonPressed());
                          },
                        ),
                      ],
                    ),
                  )
                : null,
            // ✅ BODY SEKARANG MEMANGGIL FUNGSI YANG BENAR
            body: _buildContent(),
          );
        },
      ),
    );
  }
}
