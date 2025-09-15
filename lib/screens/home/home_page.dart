import 'package:flutter/material.dart';
import 'package:funderland_indonesia/screens/content/dashboard_content.dart';
import 'package:funderland_indonesia/screens/content/event/kategori_event_content.dart';
import 'package:funderland_indonesia/screens/content/event/lokasi_event_content.dart';
import 'package:funderland_indonesia/screens/content/event/management_event_content.dart';
import 'package:funderland_indonesia/screens/content/ganti_password_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_penjualan_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_perKasir_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_perShift_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_rekap_content.dart';
import 'package:funderland_indonesia/screens/content/pengaturan_content.dart';
import 'package:funderland_indonesia/screens/content/pengguna/hak_akses_content.dart';
import 'package:funderland_indonesia/screens/content/pengguna/level_akses_content.dart';
import 'package:funderland_indonesia/screens/content/term_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/penjualan_tiket_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/riwayat_penjualan_content.dart';
import 'package:funderland_indonesia/screens/home/hoverMenu/hoverMenu.dart';
import 'package:funderland_indonesia/assets/images/gambar.dart';

// import menu tile
import 'menu/dashboard_tile.dart';
import 'menu/event_tile.dart';
import 'menu/transaksi_tile.dart';
import 'menu/laporan_tile.dart';
import 'menu/pengguna_tile.dart';
import 'menu/pengaturan_tile.dart';
import 'menu/ganti_password_tile.dart';
import 'menu/term_tile.dart';
import 'menu/logout_tile.dart';

class HomePage extends StatefulWidget {
  final bool isDesktop;

  const HomePage({super.key, required this.isDesktop});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String selectedMenu = "Dashboard";

  void changeMenu(String menu) {
    setState(() => selectedMenu = menu);
    if (!widget.isDesktop) Navigator.pop(context); // close drawer kalau mobile
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],

      // ✅ AppBar
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: !widget.isDesktop,
        title: Image.network(Gambar.background, height: 30),
        actions: widget.isDesktop
            ? [
                HoverMenu(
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
                const SizedBox(width: 20),
              ]
            : null,
        iconTheme: const IconThemeData(color: Colors.black),
      ),

      // ✅ Drawer hanya muncul di mobile/tablet
      drawer: widget.isDesktop
          ? null
          : Drawer(
              width: MediaQuery.of(context).size.width * 0.6,
              child: Column(
                children: [
                  DrawerHeader(
                    decoration: const BoxDecoration(color: Colors.white),
                    child: Center(
                      child: Image.network(Gambar.background, height: 40),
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
                        const SizedBox(height: 10),
                        EventTile(
                          selectedMenu: selectedMenu,
                          onSelect: changeMenu,
                        ),
                        const SizedBox(height: 10),
                        TransaksiTile(
                          selectedMenu: selectedMenu,
                          onSelect: changeMenu,
                        ),
                        const SizedBox(height: 10),
                        LaporanTile(
                          selectedMenu: selectedMenu,
                          onSelect: changeMenu,
                        ),
                        const SizedBox(height: 10),
                        PenggunaTile(
                          selectedMenu: selectedMenu,
                          onSelect: changeMenu,
                        ),
                        const SizedBox(height: 10),
                        PengaturanTile(
                          onTap: () => changeMenu("Pengaturan"),
                          isSelected: selectedMenu == "Pengaturan",
                        ),
                        const SizedBox(height: 10),
                        GantiPasswordTile(
                          onTap: () => changeMenu("Ganti Password"),
                          isSelected: selectedMenu == "Ganti Password",
                        ),
                        const SizedBox(height: 10),
                        TermTile(
                          onTap: () => changeMenu("Terms & Conditions"),
                          isSelected: selectedMenu == "Terms & Conditions",
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  LogoutTile(
                    onTap: () {
                      // aksi logout
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
        child: Column(
          children: [
            if (selectedMenu == 'Dashboard') const DashboardContent(),
            if (selectedMenu == 'Kategori Event') const KategoriEventContent(),
            if (selectedMenu == 'Lokasi Event') const LokasiEventContent(),
            if (selectedMenu == 'Management Event')
              const ManagementEventContent(),
            if (selectedMenu == 'Penjualan Tiket')
              const PenjualanTiketContent(),
            if (selectedMenu == 'Riwayat Penjualan')
              const RiwayatPenjualanContent(),
            if (selectedMenu == 'Laporan Penjualan')
              const LaporanPenjualanContent(),
            if (selectedMenu == 'Laporan Per Shift')
              const LaporanPerShiftContent(),
            if (selectedMenu == 'Laporan Rekap') const LaporanRekapContent(),
            if (selectedMenu == 'Laporan Per Kasir')
              const LaporanPerKasirContent(),
            if (selectedMenu == 'Level Akses') const LevelAksesContent(),
            if (selectedMenu == 'Hak Akses') const HakAksesContent(),
            if (selectedMenu == 'Pengaturan') const PengaturanContent(),
            if (selectedMenu == 'Ganti Password') const GantiPasswordContent(),
            if (selectedMenu == 'Terms & Conditions')
              const TermAndConditionContent(),
          ],
        ),
      ),
    );
  }
}
