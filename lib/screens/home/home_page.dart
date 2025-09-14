import 'package:flutter/material.dart';
import 'package:funderland_indonesia/screens/content/dashboard_content.dart';
import 'package:funderland_indonesia/screens/content/kategori_event_content.dart';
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
                const HoverMenuBar(),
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
                    decoration: BoxDecoration(color: Colors.white),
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

      // ✅ Body responsif
      body: widget.isDesktop
          ? Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Container(
                    color: Colors.white,
                    child: const Center(
                      child: Text(
                        "Konten Kiri (gambar/banner)",
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Container(
                    color: Colors.grey[200],
                    child: Center(
                      child: Text(
                        "Konten Kanan ($selectedMenu)",
                        style: const TextStyle(fontSize: 18),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 16),
              child: Center(
                child: Column(
                  children: [
                    if (selectedMenu == 'Dashboard') const DashboardContent(),
                    if (selectedMenu == 'Kategori Event')
                      const KategoriEventContent(),
                  ],
                ),
              ),
            ),
    );
  }
}
