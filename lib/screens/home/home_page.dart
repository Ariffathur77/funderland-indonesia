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
import 'package:funderland_indonesia/screens/content/cek_tiket_content.dart';

import 'package:funderland_indonesia/screens/content/dashboard_content.dart';
import 'package:funderland_indonesia/screens/content/device_content.dart';
import 'package:funderland_indonesia/screens/content/device_event_usage_content.dart';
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
import 'package:funderland_indonesia/screens/content/settings/booking_pin_page.dart';
import 'package:funderland_indonesia/screens/content/settings/kasir_pin_page.dart';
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

import 'package:funderland_indonesia/screens/home/menu/pengaturan_tile.dart';

import 'package:funderland_indonesia/screens/content/superadmin/whatsapp_login_superadmin_screen.dart';

import 'package:funderland_indonesia/widgets/app_responsive.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String selectedMenu = "";
  String? _lastUserId;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // ──────────────────────────────────────────────────────────
  // ROLE HELPERS
  // ──────────────────────────────────────────────────────────
  static bool _isSuperAdmin(User user) {
    final r = user.role.name.toLowerCase().trim();
    return r == 'super admin' || r == 'superadmin' || r == 'super-admin';
  }

  static bool _isAdmin(User user) {
    final r = user.role.name.toLowerCase().trim();
    return (r == 'admin' || r == 'administrator') && !r.contains('super');
  }

  static bool _isKasir(User user) {
    final r = user.role.name.toLowerCase().trim();
    return r == 'kasir' || r.contains('kasir') || r == 'cashier';
  }

  static bool _isFinance(User user) {
    final r = user.role.name.toLowerCase().trim();
    return r == 'finance';
  }

  static bool _isTeknisi(User user) {
    final r = user.role.name.toLowerCase().trim();
    return r.contains('teknisi') || r.contains('technician');
  }

  bool _isDesktopPlatform() {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  // ──────────────────────────────────────────────────────────
  // ACCESS CONTROL
  // ──────────────────────────────────────────────────────────
  bool _canAccessMenu(User user, String menu) {
    if (_isSuperAdmin(user)) return true;

    if (_isAdmin(user)) {
      return switch (menu) {
        'Level Akses' => false,
        'Device' => false,
        'Cek Event per Device' => false, // tambahkan ini
        'Cek Tiket' => true, // tambahkan ini
        _ => true,
      };
    }

    if (_isTeknisi(user)) {
      return switch (menu) {
        'Kategori Event' => true,
        'Lokasi Event' => true,
        'Management Event' => true,
        'Pengaturan' => true,
        'Ganti password' => true,
        'Term & Condition' => true,
        _ => false,
      };
    }

    if (_isKasir(user)) {
      return switch (menu) {
        'Cek Tiket' => true,
        'Laporan Penjualan' => true,
        'Laporan Per Shift' => true,
        'Laporan Rekap' => true,
        'Laporan Per Kasir' => true,
        _ => true,
      };
    }

    if (_isFinance(user)) {
      return switch (menu) {
        'Pengaturan' => false,
        'Dashboard' => false,
        _ => true,
      };
    }

    return switch (menu) {
      'Level Akses' => user.hasPermission('role:manage'),
      'Hak Akses' => user.hasPermission('user:manage'),
      'Cek Tiket' => false,
      'Device' => false,
      'Cek Event per Device' => false, // tambahkan ini
      'WhatsApp Login' => false,
      'PIN Kasir' => false,
      'PIN Booking' => false,
      _ => true,
    };
  }

  // ──────────────────────────────────────────────────────────
  // MENU NAVIGATION
  // ──────────────────────────────────────────────────────────
  Future<void> _onMenuSelected(String menu) async {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scaffoldKey.currentState?.isDrawerOpen == true) {
        Navigator.of(context).pop();
      }
    });

    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      if (!_canAccessMenu(authState.user, menu)) {
        _denyAndFallback(authState.user);
        return;
      }
    }

    changeMenu(menu);
  }

  void _denyAndFallback(User user) {
    changeMenu(_pickDefaultMenu(user));
  }

  void changeMenu(String menu) {
    if (!mounted) return;
    setState(() => selectedMenu = menu);
  }

  String _pickDefaultMenu(User user) {
    // Kasir → selalu Penjualan Tiket
    if (_isKasir(user)) return "Penjualan Tiket";

    // Finance → selalu Laporan Penjualan
    if (_isFinance(user)) return "Laporan Penjualan";

    // Teknisi → selalu Management Event
    if (_isTeknisi(user)) return "Management Event";

    // Super Admin & Admin → selalu Dashboard
    if (_isSuperAdmin(user) || _isAdmin(user)) return "Dashboard";

    // Role lain → cek permission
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
    return "Dashboard";
  }

  void _ensureDefaultMenu(User user) {
    // Reset menu jika user berganti (logout → login user lain)
    final currentUserId = user.id.toString();
    if (_lastUserId != null && _lastUserId != currentUserId) {
      _lastUserId = currentUserId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => selectedMenu = _pickDefaultMenu(user));
      });
      return;
    }

    _lastUserId = currentUserId;

    if (selectedMenu.isNotEmpty) return;
    final next = _pickDefaultMenu(user);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (selectedMenu.isEmpty) setState(() => selectedMenu = next);
    });
  }

  // ──────────────────────────────────────────────────────────
  // LOGOUT
  // ──────────────────────────────────────────────────────────
  void _logout(BuildContext ctx) {
    showDialog(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Konfirmasi Logout"),
        content: const Text("Apakah Anda yakin ingin keluar?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text("Batal"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              // ← Reset state sebelum logout
              setState(() {
                selectedMenu = "";
                _lastUserId = null;
              });
              context.read<AuthBloc>().add(LogoutRequested());
            },
            child: const Text("Logout", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // CONTENT ROUTER
  // ──────────────────────────────────────────────────────────
  Widget _buildContent(User user) {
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
        return _canAccessMenu(user, 'Level Akses')
            ? const LevelAksesContent()
            : const SizedBox.shrink();
      case 'Hak Akses':
        return _canAccessMenu(user, 'Hak Akses')
            ? HakAksesContent()
            : const SizedBox.shrink();
      case 'Device':
        return _isSuperAdmin(user)
            ? const DeviceContent()
            : const SizedBox.shrink();
      case 'Cek Event per Device':
        return _isSuperAdmin(user)
            ? const DeviceEventUsageContent()
            : const SizedBox.shrink();
      case 'Cek Tiket':
        return (_isSuperAdmin(user) || _isAdmin(user) || _isKasir(user))
            ? const CekTiketContent()
            : const SizedBox.shrink();
      case 'PIN Kasir':
        return (_isSuperAdmin(user) || _isAdmin(user) || _isFinance(user))
            ? const KasirPinPage()
            : const SizedBox.shrink();
      case 'PIN Booking':
        return (_isSuperAdmin(user) || _isAdmin(user) || _isFinance(user))
            ? const BookingPinPage()
            : const SizedBox.shrink();
      case 'Pengaturan':
        return const PengaturanContent();
      case 'Ganti password':
        return const GantiPasswordContent();
      case 'Term & Condition':
        return const TermAndConditionContent();
      default:
        return Center(child: Text("Menu tidak ditemukan: $selectedMenu"));
    }
  }

  // ──────────────────────────────────────────────────────────
  // DRAWER
  // ──────────────────────────────────────────────────────────
  Widget _buildDrawerContent(User user) {
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);

    final bool isSuperAdmin = _isSuperAdmin(user);
    final bool isAdmin = _isAdmin(user);
    final bool isKasir = _isKasir(user);
    final bool isTeknisi = _isTeknisi(user);
    final bool isFinance = _isFinance(user);

    bool can(String perm) => isSuperAdmin || user.hasPermission(perm);

    // ── Helpers ──────────────────────────────────────────
    Widget sectionHeader(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.grey.shade500,
          letterSpacing: 1.2,
        ),
      ),
    );

    Widget divider() =>
        Divider(height: 8, thickness: 1, color: Colors.grey.shade100);

    /// Generic tile helper — keeps styling consistent
    Widget menuTile({
      required String title,
      required IconData icon,
      Color? iconColor,
      String? badge,
      Color? badgeColor,
    }) {
      final bool isSelected = selectedMenu == title;
      final Color tileIconColor =
          iconColor ?? (isSelected ? Colors.orange : Colors.grey.shade600);

      return ListTile(
        dense: true,
        leading: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: isSelected
                ? Colors.orange.withOpacity(0.12)
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: tileIconColor),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.orange.shade800 : Colors.black87,
                ),
              ),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: (badgeColor ?? Colors.orange).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: badgeColor ?? Colors.orange.shade700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
          ],
        ),
        selected: isSelected,
        selectedTileColor: Colors.orange.shade50,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        onTap: () => _onMenuSelected(title),
      );
    }

    return Column(
      children: [
        // ── Header ──────────────────────────────────────────
        _DrawerHeader(user: user, isMobileSmall: isMobileSmall),

        // ── Menu List ────────────────────────────────────────
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            children: [
              // ======= KASIR ONLY =================================
              if (isKasir && !isAdmin && !isSuperAdmin) ...[
                sectionHeader('Transaksi'),
                TransaksiTile(
                  selectedMenu: selectedMenu,
                  onSelect: _onMenuSelected,
                ),
                divider(),
                menuTile(
                  title: 'Cek Tiket',
                  icon: Icons.qr_code_scanner_rounded,
                ),
                divider(),
                sectionHeader('Laporan'),
                LaporanTile(
                  selectedMenu: selectedMenu,
                  onSelect: _onMenuSelected,
                ),
                divider(),
                sectionHeader('Akun'),
                if (!_isFinance(user))
                  PengaturanTile(
                    selectedMenu: selectedMenu,
                    onSelect: _onMenuSelected,
                  ),
                menuTile(
                  title: 'Ganti password',
                  icon: Icons.lock_outline_rounded,
                ),
                TermTile(
                  isSelected: selectedMenu == 'Term & Condition',
                  onTap: () => _onMenuSelected('Term & Condition'),
                ),
              ]
              // ======= TEKNISI ONLY (hanya Event) ===================
              else if (isTeknisi && !isAdmin && !isSuperAdmin) ...[
                sectionHeader('Event'),
                EventTile(
                  selectedMenu: selectedMenu,
                  onSelect: _onMenuSelected,
                ),
                // divider(),
                // sectionHeader('Akun'),
                // PengaturanTile(
                //   selectedMenu: selectedMenu,
                //   onSelect: _onMenuSelected,
                // ),
                menuTile(
                  title: 'Ganti password',
                  icon: Icons.lock_outline_rounded,
                ),
                TermTile(
                  isSelected: selectedMenu == 'Term & Condition',
                  onTap: () => _onMenuSelected('Term & Condition'),
                ),
              ]
              // ======= NON-KASIR (Admin, Super Admin, Finance, dll) =====
              else ...[
                // ── Utama ──
                if (!isFinance) ...[
                  sectionHeader('Utama'),
                  DashboardTile(
                    isSelected: selectedMenu == 'Dashboard',
                    onTap: () => _onMenuSelected('Dashboard'),
                  ),
                ],

                // ── Event ──
                if (isSuperAdmin ||
                    isAdmin ||
                    can('event:manage') ||
                    can('event_category:manage') ||
                    can('event_location:manage')) ...[
                  divider(),
                  sectionHeader('Event'),
                  EventTile(
                    selectedMenu: selectedMenu,
                    onSelect: _onMenuSelected,
                  ),
                ],

                // ── Transaksi ──
                if (isSuperAdmin ||
                    isAdmin ||
                    can('transaction:create') ||
                    can('transaction:read')) ...[
                  divider(),
                  sectionHeader('Transaksi'),
                  TransaksiTile(
                    selectedMenu: selectedMenu,
                    onSelect: _onMenuSelected,
                  ),
                  if (isSuperAdmin || isAdmin || isKasir)
                    menuTile(
                      title: 'Cek Tiket',
                      icon: Icons.qr_code_scanner_rounded,
                    ),
                ],

                // ── Laporan ──
                if (isSuperAdmin || isAdmin || can('report:view')) ...[
                  divider(),
                  sectionHeader('Laporan'),
                  LaporanTile(
                    selectedMenu: selectedMenu,
                    onSelect: _onMenuSelected,
                  ),
                ],

                // ── Pengguna ──
                if (isSuperAdmin ||
                    isAdmin ||
                    can('user:manage') ||
                    can('role:manage')) ...[
                  divider(),
                  sectionHeader('Pengguna'),
                  PenggunaTile(
                    selectedMenu: selectedMenu,
                    onSelect: _onMenuSelected,
                  ),
                ],

                // ── Sistem ──
                if (isSuperAdmin) ...[
                  divider(),
                  sectionHeader('Sistem'),
                  DeviceTile(
                    isSelected: selectedMenu == 'Device',
                    onTap: () => _onMenuSelected('Device'),
                  ),
                  menuTile(
                    title: 'Cek Event per Device',
                    icon: Icons.fact_check_outlined,
                  ),
                  menuTile(
                    title: 'WhatsApp Login',
                    icon: Icons.qr_code_2_rounded,
                  ),
                  menuTile(title: 'PIN Kasir', icon: Icons.password_rounded),
                  menuTile(
                    title: 'PIN Booking',
                    icon: Icons.lock_clock_rounded,
                  ),
                ] else if (isAdmin) ...[
                  divider(),
                  sectionHeader('Sistem'),
                  menuTile(
                    title: 'WhatsApp Login',
                    icon: Icons.qr_code_2_rounded,
                  ),
                  menuTile(title: 'PIN Kasir', icon: Icons.password_rounded),
                  menuTile(
                    title: 'PIN Booking',
                    icon: Icons.lock_clock_rounded,
                  ),
                ] else if (isFinance) ...[
                  divider(),
                  sectionHeader('Sistem'),
                  menuTile(title: 'PIN Kasir', icon: Icons.password_rounded),
                  menuTile(
                    title: 'PIN Booking',
                    icon: Icons.lock_clock_rounded,
                  ),
                ],

                // ── Akun ──
                divider(),
                sectionHeader('Akun'),
                if (!_isFinance(user))
                  PengaturanTile(
                    selectedMenu: selectedMenu,
                    onSelect: _onMenuSelected,
                  ),
                menuTile(
                  title: 'Ganti password',
                  icon: Icons.lock_outline_rounded,
                ),
                TermTile(
                  isSelected: selectedMenu == 'Term & Condition',
                  onTap: () => _onMenuSelected('Term & Condition'),
                ),
              ],
            ],
          ),
        ),

        // ── Footer Logout ────────────────────────────────────
        const Divider(height: 1),
        LogoutTile(onTap: () => _logout(context)),
        SizedBox(height: sizes.gapSm),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────
  // BUILD
  // ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    AppSizes.of(context);
    final authState = context.watch<AuthBloc>().state;

    if (authState is! AuthAuthenticated) return const LoginPage();

    final user = authState.user;
    _ensureDefaultMenu(user);

    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;
    final bool isTablet = device == DeviceSize.tablet;
    final bool isDesktop = device == DeviceSize.desktop;

    final bool isDesktopPlatform = _isDesktopPlatform();
    final bool isCompactDesktop = isDesktopPlatform && !isDesktop;
    final bool showDrawerMenu = isMobile || isTablet || isCompactDesktop;
    final bool isDesktopWide = isDesktop && isDesktopPlatform;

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
          builder: (context, _) => Row(
            children: [
              Flexible(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    height: 30,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: CachedNetworkImage(
                        imageUrl: Gambar.logo,
                        height: 30,
                        fit: BoxFit.contain,
                        placeholder: (_, __) => const SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        errorWidget: (_, __, ___) =>
                            const Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: isDesktopWide
            ? [
                // Hover nav menu
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: HoverMenu(
                      selectedMenu: selectedMenu,
                      onMenuSelected: _onMenuSelected,
                      userRole: user.role.name,
                    ),
                  ),
                ),
                // Beli Tiket shortcut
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
                // Logout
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
          child: _buildContent(user),
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
// DRAWER HEADER — extracted widget
// ────────────────────────────────────────────────────────────
class _DrawerHeader extends StatelessWidget {
  final User user;
  final bool isMobileSmall;

  const _DrawerHeader({required this.user, required this.isMobileSmall});

  String get _roleLabel {
    final r = user.role.name.toLowerCase().trim();
    if (r == 'super admin' || r == 'superadmin' || r == 'super-admin') {
      return 'Super Admin';
    }
    if ((r == 'admin' || r == 'administrator') && !r.contains('super')) {
      return 'Admin';
    }
    if (r == 'kasir' || r.contains('kasir') || r == 'cashier') return 'Kasir';
    if (r == 'finance') return 'Finance';
    if (r.contains('teknisi') || r.contains('technician')) return 'Teknisi';
    return user.role.name;
  }

  Color get _roleColor {
    final r = user.role.name.toLowerCase().trim();
    if (r.contains('super')) return Colors.deepPurple.shade300;
    if (r.contains('admin')) return Colors.blue.shade300;
    if (r == 'finance') return Colors.amber.shade300;
    if (r.contains('teknisi') || r.contains('technician')) {
      return Colors.teal.shade300;
    }
    return Colors.white70;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
              placeholder: (_, __) => const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              errorWidget: (_, __, ___) =>
                  const Icon(Icons.error, color: Colors.white),
            ),
            const SizedBox(height: 12),
            // Role badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _roleColor.withOpacity(0.30),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _roleColor.withOpacity(0.50)),
              ),
              child: Text(
                _roleLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              user.name,
              style: TextStyle(
                color: Colors.white,
                fontSize: isMobileSmall ? 16 : 18,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              user.email ?? '',
              style: TextStyle(
                color: Colors.white.withOpacity(0.85),
                fontSize: isMobileSmall ? 11 : 13,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
