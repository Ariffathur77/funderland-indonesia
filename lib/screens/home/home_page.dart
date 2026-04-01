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
import 'package:funderland_indonesia/screens/content/laporan/laporan_penjualan_content.dart';
import 'package:funderland_indonesia/screens/content/laporan/laporan_rekap_content.dart';
import 'package:funderland_indonesia/screens/content/pengguna/hak_akses_content.dart';
import 'package:funderland_indonesia/screens/content/pengguna/level_akses_content.dart';
import 'package:funderland_indonesia/screens/content/pengaturan_content.dart';
import 'package:funderland_indonesia/screens/content/ganti_password_content.dart';
import 'package:funderland_indonesia/screens/content/term_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/penjualan_tiket_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/riwayat_penjualan_content.dart';

import 'package:funderland_indonesia/screens/home/hoverMenu/hoverMenu.dart';
import 'package:funderland_indonesia/screens/home/menu/dashboard_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/device_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/event_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/laporan_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/logout_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/pengguna_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/term_tile.dart';
import 'package:funderland_indonesia/screens/home/menu/transaksi_tile.dart';
import 'package:funderland_indonesia/screens/content/superadmin/whatsapp_login_superadmin_screen.dart';

import 'package:funderland_indonesia/widgets/app_responsive.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String selectedMenu = "";
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // =========================
  // ✅ UTILITY: semua klik menu wajib lewat sini
  // =========================
  Future<void> _onMenuSelected(String menu) async {
    // tutup drawer kalau kebuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scaffoldKey.currentState?.isDrawerOpen == true) {
        Navigator.of(context).pop();
      }
    });

    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      final user = authState.user;

      if (!_canAccessMenu(user, menu)) {
        _denyAndFallback(user);
        return; // STOP, jangan changeMenu(menu)
      }
    }

    changeMenu(menu);
  }

  bool _isDesktopPlatform() {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  bool _isSuperAdmin(User user) {
    final roleLower = user.role.name.toLowerCase().trim();
    return roleLower == 'super admin' ||
        roleLower == 'superadmin' ||
        roleLower == 'super-admin';
  }

  bool _isAdmin(User user) {
    final roleLower = user.role.name.toLowerCase().trim();
    return (roleLower == 'admin' || roleLower == 'administrator') &&
        !roleLower.contains('super');
  }

  bool _canAccessMenu(User user, String menu) {
    // Superadmin boleh semua
    if (_isSuperAdmin(user)) return true;

    // ✅ Admin boleh akses menu Pengguna (Hak Akses saja, bukan Level Akses)
    if (_isAdmin(user)) {
      switch (menu) {
        case 'Level Akses':
          return false; // Admin tidak boleh kelola level/role
        case 'Hak Akses':
          return true; // Admin boleh kelola user
        case 'WhatsApp Login':
          return true;
        default:
          return true;
      }
    }

    switch (menu) {
      case 'Level Akses':
        return user.hasPermission('role:manage');
      case 'Hak Akses':
        return user.hasPermission('user:manage');
      case 'WhatsApp Login':
        return false;
      default:
        return true;
    }
  }

  void _denyAndFallback(User user) {
    // Silent: tidak tampil apa-apa
    final fallback = _pickDefaultMenu(user);
    changeMenu(fallback);
  }

  void changeMenu(String menu) {
    if (!mounted) return;
    setState(() => selectedMenu = menu);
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

  // ================= CONTENT =================
  Widget _buildContent() {
    switch (selectedMenu) {
      case 'Dashboard':
        return const DashboardContent();
      case 'WhatsApp Login':
        return const WhatsAppLoginSuperAdminScreen();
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
        {
          final st = context.read<AuthBloc>().state;
          if (st is AuthAuthenticated) {
            final u = st.user;
            if (_canAccessMenu(u, 'Level Akses')) {
              return const LevelAksesContent();
            }
            return const SizedBox.shrink();
          }
          return const SizedBox.shrink();
        }
      case 'Hak Akses':
        {
          final st = context.read<AuthBloc>().state;
          if (st is AuthAuthenticated) {
            final u = st.user;
            if (_canAccessMenu(u, 'Hak Akses')) {
              return HakAksesContent();
            }
            return const SizedBox.shrink();
          }
          return const SizedBox.shrink();
        }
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

  // ================= DRAWER =================
  Widget _buildDrawerContent(User user) {
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);

    final roleLower = (user.role.name).toLowerCase().trim();
    final bool isKasir =
        roleLower == 'kasir' ||
        roleLower.contains('kasir') ||
        roleLower == 'cashier';
    final bool isSuperAdmin =
        roleLower == 'super admin' ||
        roleLower == 'superadmin' ||
        roleLower == 'super-admin';
    final bool isAdmin =
        (roleLower == 'admin' || roleLower == 'administrator') &&
        !roleLower.contains('super');

    // helper biar rapi
    bool can(String perm) => isSuperAdmin || user.hasPermission(perm);

    return Column(
      children: [
        // ===== header tetap =====
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobileSmall ? 16 : 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.orange.shade400, Colors.orange.shade600],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CachedNetworkImage(
                  imageUrl: Gambar.logo,
                  height: isMobileSmall ? 34 : 40,
                  placeholder: (context, url) => const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  errorWidget: (context, url, error) => const Icon(Icons.error),
                ),
                const SizedBox(height: 12),
                Text(
                  isSuperAdmin ? 'Super Admin' : user.name,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isMobileSmall ? 16 : 18,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  user.email,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: isMobileSmall ? 12 : 14,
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
              if (isKasir) ...[
                TransaksiTile(
                  selectedMenu: selectedMenu,
                  onSelect: (menu) => _onMenuSelected(menu),
                ),
                LaporanTile(
                  selectedMenu: selectedMenu,
                  onSelect: (menu) => _onMenuSelected(menu),
                ),
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Ganti password'),
                  selected: selectedMenu == 'Ganti password',
                  onTap: () => _onMenuSelected('Ganti password'),
                ),
                TermTile(
                  isSelected: selectedMenu == "Term & Condition",
                  onTap: () => _onMenuSelected("Term & Condition"),
                ),
              ] else ...[
                if (can('dashboard:view'))
                  DashboardTile(
                    isSelected: selectedMenu == "Dashboard",
                    onTap: () => _onMenuSelected("Dashboard"),
                  ),

                if (isSuperAdmin ||
                    user.hasPermission('event:manage') ||
                    user.hasPermission('event_category:manage') ||
                    user.hasPermission('event_location:manage'))
                  EventTile(
                    selectedMenu: selectedMenu,
                    onSelect: (menu) => _onMenuSelected(menu),
                  ),

                if (isSuperAdmin ||
                    user.hasPermission('transaction:create') ||
                    user.hasPermission('transaction:read'))
                  TransaksiTile(
                    selectedMenu: selectedMenu,
                    onSelect: (menu) => _onMenuSelected(menu),
                  ),

                if (can('report:view'))
                  LaporanTile(
                    selectedMenu: selectedMenu,
                    onSelect: (menu) => _onMenuSelected(menu),
                  ),

                // ✅ Admin dan SuperAdmin tampilkan menu Pengguna
                // Admin hanya bisa akses Hak Akses (bukan Level Akses)
                if (isSuperAdmin ||
                    isAdmin ||
                    user.hasPermission('user:manage') ||
                    user.hasPermission('role:manage'))
                  PenggunaTile(
                    selectedMenu: selectedMenu,
                    onSelect: (menu) => _onMenuSelected(menu),
                  ),

                if (isSuperAdmin && can('device:manage'))
                  DeviceTile(
                    isSelected: selectedMenu == "Device",
                    onTap: () => _onMenuSelected("Device"),
                  ),

                // WhatsApp khusus Super Admin dan Admin
                if (isSuperAdmin || isAdmin)
                  ListTile(
                    leading: const Icon(Icons.qr_code_2),
                    title: const Text('WhatsApp Login'),
                    selected: selectedMenu == 'WhatsApp Login',
                    onTap: () => _onMenuSelected('WhatsApp Login'),
                  ),
              ],

              const Divider(height: 24, thickness: 1),

              if (!isKasir)
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Ganti password'),
                  selected: selectedMenu == 'Ganti password',
                  onTap: () => _onMenuSelected('Ganti password'),
                ),

              if (!isKasir)
                TermTile(
                  isSelected: selectedMenu == "Term & Condition",
                  onTap: () => _onMenuSelected("Term & Condition"),
                ),
            ],
          ),
        ),

        const Divider(height: 1),
        LogoutTile(onTap: () => _logout(context)),
        SizedBox(height: sizes.gapSm),
      ],
    );
  }

  String _pickDefaultMenu(User user) {
    final roleLower = user.role.name.toLowerCase().trim();
    final bool isKasir =
        roleLower == 'kasir' ||
        roleLower.contains('kasir') ||
        roleLower == 'cashier';
    final bool isSuperAdmin =
        roleLower == 'super admin' ||
        roleLower == 'superadmin' ||
        roleLower == 'super-admin';
    if (isKasir) return "Penjualan Tiket";
    if (user.hasPermission('dashboard:view')) return "Dashboard";
    if (user.hasPermission('report:view')) return "Laporan Penjualan";
    if (user.hasPermission('transaction:create') ||
        user.hasPermission('transaction:read'))
      return "Penjualan Tiket";
    if (user.hasPermission('event:manage') ||
        user.hasPermission('event_category:manage') ||
        user.hasPermission('event_location:manage'))
      return "Management Event";
    if (user.hasPermission('user:manage') || user.hasPermission('role:manage'))
      return "Hak Akses";
    if (isSuperAdmin && user.hasPermission('device:manage')) return "Device";
    return "Dashboard";
  }

  void _ensureDefaultMenu(User user) {
    if (selectedMenu.isNotEmpty) return;

    final next = _pickDefaultMenu(user);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (selectedMenu.isEmpty) setState(() => selectedMenu = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    AppSizes.of(context);
    final authState = context.watch<AuthBloc>().state;

    if (authState is! AuthAuthenticated) {
      return const LoginPage();
    }

    final user = authState.user;
    user.role.name.toLowerCase().trim();
    _ensureDefaultMenu(user);

    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;
    final bool isTablet = device == DeviceSize.tablet;
    final bool isDesktop = device == DeviceSize.desktop;

    final bool isCompactDesktop = _isDesktopPlatform() && !isDesktop;
    final bool showDrawerMenu = isMobile || isTablet || isCompactDesktop;

    final bool isDesktopWide = isDesktop && _isDesktopPlatform();

    final double w = MediaQuery.of(context).size.width;
    final double drawerW = isMobileSmall
        ? w * 0.86
        : isMobile
        ? w * 0.78
        : isTablet
        ? w * 0.46
        : 360;

    final double bodyPad = isMobileSmall
        ? 6.0
        : (isMobile ? 8.0 : (isTablet ? 12.0 : 16.0));

    final double actionPad = isMobileSmall ? 2 : 6;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        automaticallyImplyLeading: showDrawerMenu,
        backgroundColor: Colors.white,
        elevation: isMobile ? 1 : 2,
        shadowColor: Colors.grey.withOpacity(0.3),
        centerTitle: isMobile,
        titleSpacing: 4,
        iconTheme: const IconThemeData(color: Colors.black),
        title: LayoutBuilder(
          builder: (context, c) {
            final logoH = 30.0;

            return Row(
              children: [
                Flexible(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      height: logoH,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: CachedNetworkImage(
                          imageUrl: Gambar.logo,
                          height: logoH,
                          fit: BoxFit.contain,
                          placeholder: (_, __) => SizedBox(
                            height: logoH,
                            width: logoH,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          ),
                          errorWidget: (_, __, ___) => Icon(
                            Icons.image_not_supported_outlined,
                            size: logoH,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),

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
                          onMenuSelected: (menu) => _onMenuSelected(menu),
                          userRole: user.role.name,
                        ),
                      ],
                    ),
                  ),
                ),
                if (user.hasPermission('transaction:create') ||
                    user.hasPermission('sale:create'))
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    child: ElevatedButton.icon(
                      onPressed: () => _onMenuSelected('Penjualan Tiket'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                      ),
                      icon: const Icon(Icons.add_shopping_cart, size: 18),
                      label: const Text(
                        "Beli Tiket",
                        style: TextStyle(fontSize: 14),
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
                if (user.hasPermission('transaction:create') ||
                    user.hasPermission('sale:create'))
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: actionPad),
                    child: IconButton(
                      icon: const Icon(Icons.add_shopping_cart),
                      onPressed: () => _onMenuSelected('Penjualan Tiket'),
                      tooltip: 'Beli Tiket',
                      color: Colors.orange,
                      visualDensity: isMobileSmall
                          ? VisualDensity.compact
                          : null,
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.only(right: isMobileSmall ? 4 : 8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.power_settings_new, size: 20),
                      onPressed: () => _logout(context),
                      tooltip: 'Logout',
                      color: Colors.red.shade700,
                      visualDensity: isMobileSmall
                          ? VisualDensity.compact
                          : null,
                    ),
                  ),
                ),
              ],
      ),

      drawer: showDrawerMenu
          ? Drawer(width: drawerW, child: _buildDrawerContent(user))
          : null,

      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(bodyPad),
          child: _buildContent(),
        ),
      ),
    );
  }
}
