// ignore_for_file: file_names
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

class HoverMenu extends StatelessWidget {
  final String selectedMenu;
  final ValueChanged<String> onMenuSelected;
  final String? userRole;

  const HoverMenu({
    super.key,
    required this.selectedMenu,
    required this.onMenuSelected,
    this.userRole,
  });

  String _getRole(BuildContext context) {
    final fromParam = (userRole ?? '').trim();
    if (fromParam.isNotEmpty) return fromParam.toLowerCase();

    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      return (authState.user.role.name).trim().toLowerCase();
    }
    return '';
  }

  bool _isKasir(BuildContext context) =>
      _getRole(context).contains('kasir') ||
      _getRole(context).contains('cashier');

  bool _isSuperAdmin(BuildContext context) =>
      _getRole(context).contains('super') &&
      _getRole(context).contains('admin');

  bool _isAdmin(BuildContext context) {
    final role = _getRole(context);
    return role.contains('admin') && !role.contains('super');
  }

  AuthAuthenticated? _auth(BuildContext context) {
    final st = context.read<AuthBloc>().state;
    return st is AuthAuthenticated ? st : null;
  }

  bool _can(BuildContext context, String perm) {
    if (_isSuperAdmin(context)) return true;

    final auth = _auth(context);
    if (auth == null) return false;

    return auth.user.hasPermission(perm);
  }

  @override
  Widget build(BuildContext context) {
    final isKasir = _isKasir(context);
    final isSuperAdmin = _isSuperAdmin(context);
    final isAdmin = _isAdmin(context);

    // ✅ KASIR: hanya TRANSAKSI + LAPORAN + PENGATURAN + Ganti Password + Term & Condition
    if (isKasir) {
      return _wrapContainer(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _HoverMenuItem(
              title: "Transaksi",
              icon: Icons.payment,
              submenu: const ["Penjualan Tiket", "Riwayat Penjualan"],
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
            ),
            const SizedBox(width: 12),
            _HoverMenuItem(
              title: "Laporan",
              icon: Icons.bar_chart,
              submenu: const [
                "Laporan Penjualan",
                "Laporan Per Shift",
                "Laporan Rekap",
                "Laporan Per Kasir",
              ],
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
            ),
            const SizedBox(width: 12),
            _HoverMenuItem(
              title: "Pengaturan",
              icon: Icons.settings,
              submenu: null,
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
              enabled: true,
            ),
            const SizedBox(width: 12),
            _HoverMenuItem(
              title: "Ganti password",
              icon: Icons.lock_rounded,
              submenu: null,
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
            ),
            const SizedBox(width: 12),
            _HoverMenuItem(
              title: "Term & Condition",
              icon: Icons.description,
              submenu: null,
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
            ),
          ],
        ),
      );
    }

    // ✅ Bangun submenu Pengguna berdasarkan role
    // - SuperAdmin: Level Akses + Hak Akses
    // - Admin: Hak Akses saja (tidak boleh kelola Level/Role)
    // - Role lain dengan permission: sesuai permission
    List<String> penggunaSubmenu = [];

    if (isSuperAdmin) {
      // SuperAdmin: semua submenu Pengguna
      penggunaSubmenu = ["Level Akses", "Hak Akses"];
    } else if (isAdmin) {
      // Admin: hanya Hak Akses
      penggunaSubmenu = ["Hak Akses"];
    } else {
      // Role lain: cek permission
      if (_can(context, 'role:manage')) {
        penggunaSubmenu.add("Level Akses");
      }
      if (_can(context, 'user:manage')) {
        penggunaSubmenu.add("Hak Akses");
      }
    }

    // ✅ daftar menu non-kasir
    final List<Map<String, dynamic>> menus = [
      {"title": "Dashboard", "icon": Icons.home},
      {
        "title": "Event",
        "icon": Icons.event_note,
        "submenu": ["Kategori Event", "Lokasi Event", "Management Event"],
      },
      {
        "title": "Transaksi",
        "icon": Icons.payment,
        "submenu": ["Penjualan Tiket", "Riwayat Penjualan"],
      },
      {
        "title": "Laporan",
        "icon": Icons.bar_chart,
        "submenu": [
          "Laporan Penjualan",
          "Laporan Per Shift",
          "Laporan Rekap",
          "Laporan Per Kasir",
        ],
      },

      // ✅ Pengguna muncul untuk SuperAdmin, Admin, atau yang punya permission
      if (penggunaSubmenu.isNotEmpty)
        {"title": "Pengguna", "icon": Icons.people, "submenu": penggunaSubmenu},

      // ✅ Device hanya untuk Super Admin
      if (isSuperAdmin) {"title": "Device", "icon": Icons.devices_other},

      // ✅ WhatsApp Login khusus Super Admin dan Admin
      if (isSuperAdmin || isAdmin)
        {"title": "WhatsApp Login", "icon": Icons.qr_code_2},

      {"title": "Pengaturan", "icon": Icons.settings, "enabled": true},
      {"title": "Ganti password", "icon": Icons.lock_rounded},
      {"title": "Term & Condition", "icon": Icons.description},
    ];

    return _wrapContainer(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: menus.map((menu) {
          return Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: _HoverMenuItem(
              title: menu["title"] as String,
              icon: menu["icon"] as IconData?,
              submenu: menu["submenu"] as List<String>?,
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
              enabled: menu["enabled"] as bool? ?? true,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _wrapContainer({required Widget child}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _HoverMenuItem extends StatefulWidget {
  final String title;
  final IconData? icon;
  final List<String>? submenu;
  final String selectedMenu;
  final ValueChanged<String> onSelected;
  final bool enabled;

  const _HoverMenuItem({
    required this.title,
    this.icon,
    this.submenu,
    required this.selectedMenu,
    required this.onSelected,
    this.enabled = true,
  });

  @override
  State<_HoverMenuItem> createState() => _HoverMenuItemState();
}

class _HoverMenuItemState extends State<_HoverMenuItem> {
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    final bool hasSubmenu =
        widget.submenu != null && widget.submenu!.isNotEmpty;

    final bool isActive = hasSubmenu
        ? widget.submenu!.contains(widget.selectedMenu)
        : widget.selectedMenu == widget.title;

    final bool isDisabled = !widget.enabled;
    final Color disabledColor = Colors.grey.shade400;
    final Color activeColor = isDisabled
        ? disabledColor
        : (_isHovering || isActive
              ? Theme.of(context).primaryColor
              : Colors.black87);

    if (!hasSubmenu) {
      return MouseRegion(
        onEnter: (_) => setState(() => _isHovering = true),
        onExit: (_) => setState(() => _isHovering = false),
        child: Container(
          decoration: BoxDecoration(
            color: isDisabled
                ? Colors.transparent
                : (_isHovering || isActive
                      ? Colors.orange.shade50
                      : Colors.transparent),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextButton.icon(
            onPressed: isDisabled
                ? null
                : () => widget.onSelected(widget.title),
            icon: widget.icon != null
                ? Icon(widget.icon, size: 18, color: activeColor)
                : const SizedBox.shrink(),
            label: Text(
              widget.title,
              style: TextStyle(color: activeColor, fontWeight: FontWeight.w500),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: Container(
        decoration: BoxDecoration(
          color: isDisabled
              ? Colors.transparent
              : (_isHovering || isActive
                    ? Colors.orange.shade50
                    : Colors.transparent),
          borderRadius: BorderRadius.circular(12),
        ),
        child: PopupMenuButton<String>(
          onSelected: isDisabled ? null : (value) => widget.onSelected(value),
          enabled: !isDisabled,
          offset: const Offset(0, 45),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          elevation: 4,
          color: Colors.white,
          itemBuilder: (context) => widget.submenu!.map((item) {
            final bool isSubmenuSelected = widget.selectedMenu == item;
            return PopupMenuItem<String>(
              value: item,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  item,
                  style: TextStyle(
                    color: isSubmenuSelected ? Colors.orange : Colors.black87,
                    fontWeight: isSubmenuSelected
                        ? FontWeight.w600
                        : FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
              ),
            );
          }).toList(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                if (widget.icon != null)
                  Icon(widget.icon, size: 18, color: activeColor),
                const SizedBox(width: 8),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: activeColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_drop_down,
                  // ignore: deprecated_member_use
                  color: activeColor.withOpacity(0.7),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
