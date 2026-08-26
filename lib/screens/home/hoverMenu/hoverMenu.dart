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

  // ──────────────────────────────────────────────────────────
  // ROLE HELPERS
  // ──────────────────────────────────────────────────────────
  String _getRole(BuildContext context) {
    final fromParam = (userRole ?? '').trim();
    if (fromParam.isNotEmpty) return fromParam.toLowerCase();
    final st = context.read<AuthBloc>().state;
    return st is AuthAuthenticated
        ? st.user.role.name.trim().toLowerCase()
        : '';
  }

  bool _isKasir(BuildContext context) {
    final r = _getRole(context);
    return r.contains('kasir') || r.contains('cashier');
  }

  bool _isSuperAdmin(BuildContext context) {
    final r = _getRole(context);
    return r.contains('super') && r.contains('admin');
  }

  bool _isAdmin(BuildContext context) {
    final r = _getRole(context);
    return r.contains('admin') && !r.contains('super');
  }

  bool _isFinance(BuildContext context) {
    final r = _getRole(context);
    return r == 'finance';
  }

  bool _isTeknisi(BuildContext context) {
    final r = _getRole(context);
    return r.contains('teknisi') || r.contains('technician');
  }

  AuthAuthenticated? _auth(BuildContext context) {
    final st = context.read<AuthBloc>().state;
    return st is AuthAuthenticated ? st : null;
  }

  bool _can(BuildContext context, String perm) {
    if (_isSuperAdmin(context)) return true;
    return _auth(context)?.user.hasPermission(perm) ?? false;
  }

  // ──────────────────────────────────────────────────────────
  // BUILD
  // ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isKasir = _isKasir(context);
    final isSuperAdmin = _isSuperAdmin(context);
    final isAdmin = _isAdmin(context);
    final isFinance = _isFinance(context);
    final isTeknisi = _isTeknisi(context);

    // ── KASIR ─────────────────────────────────────────────
    if (isKasir) {
      List<String> pengaturanSub = ['Ganti password', 'Term & Condition'];
      if (!isFinance) pengaturanSub.insert(0, 'Pengaturan');

      return _wrapContainer(
        child: _buildRow([
          _item(
            'Transaksi',
            Icons.payment,
            sub: ['Penjualan Tiket', 'Riwayat Penjualan', 'Cek Tiket'],
          ),
          _item(
            'Laporan',
            Icons.bar_chart,
            sub: [
              'Laporan Penjualan',
              'Laporan Per Shift',
              'Laporan Rekap',
              'Laporan Per Kasir',
            ],
          ),
          _item('Pengaturan', Icons.settings, sub: pengaturanSub),
        ], context),
      );
    }

    // ── TEKNISI (khusus event saja) ─────────────────────────
    if (isTeknisi && !isAdmin && !isSuperAdmin) {
      return _wrapContainer(
        child: _buildRow([
          _item(
            'Event',
            Icons.event_note,
            sub: ['Kategori Event', 'Lokasi Event', 'Management Event'],
          ),
          _item(
            'Pengaturan',
            Icons.settings,
            sub: ['Pengaturan', 'Ganti password', 'Term & Condition'],
          ),
        ], context),
      );
    }

    // ── Pengguna submenu sesuai role ───────────────────────
    List<String> penggunaSubmenu = [];
    if (isSuperAdmin) {
      penggunaSubmenu = ['Level Akses', 'Hak Akses'];
    } else if (isAdmin) {
      penggunaSubmenu = ['Hak Akses'];
    } else {
      if (_can(context, 'role:manage')) penggunaSubmenu.add('Level Akses');
      if (_can(context, 'user:manage')) penggunaSubmenu.add('Hak Akses');
    }

    // ── NON-KASIR ──────────────────────────────────────────
    final List<_MenuDef> menus = [
      // Utama
      if (!isFinance) _MenuDef('Dashboard', Icons.home),

      // Event
      if (isSuperAdmin ||
          isAdmin ||
          _can(context, 'event:manage') ||
          _can(context, 'event_category:manage') ||
          _can(context, 'event_location:manage'))
        _MenuDef(
          'Event',
          Icons.event_note,
          sub: ['Kategori Event', 'Lokasi Event', 'Management Event'],
        ),

      // Transaksi
      if (isSuperAdmin ||
          isAdmin ||
          _can(context, 'transaction:create') ||
          _can(context, 'transaction:read'))
        _MenuDef(
          'Transaksi',
          Icons.payment,
          sub: ['Penjualan Tiket', 'Riwayat Penjualan', 'Cek Tiket'],
        ),

      // Laporan
      if (isSuperAdmin || isAdmin || _can(context, 'report:view'))
        _MenuDef(
          'Laporan',
          Icons.bar_chart,
          sub: [
            'Laporan Penjualan',
            'Laporan Per Shift',
            'Laporan Rekap',
            'Laporan Per Kasir',
          ],
        ),

      // Pengguna
      if (penggunaSubmenu.isNotEmpty)
        _MenuDef('Pengguna', Icons.people, sub: penggunaSubmenu),

      // Device — Super Admin only
      if (isSuperAdmin)
        _MenuDef('Device', Icons.devices_other, isSuperAdminOnly: true),

      // Cek Event per Device — Super Admin only
      if (isSuperAdmin)
        _MenuDef(
          'Cek Event per Device',
          Icons.fact_check_outlined,
          isSuperAdminOnly: true,
        ),

      // WhatsApp Login — Super Admin + Admin
      if (isSuperAdmin || isAdmin) _MenuDef('WhatsApp Login', Icons.qr_code_2),

      // PIN Kasir — Super Admin + Admin + Finance
      if (isSuperAdmin || isAdmin || isFinance)
        _MenuDef('PIN Kasir', Icons.password),

      // PIN Booking — Super Admin + Admin + Finance
      if (isSuperAdmin || isAdmin || isFinance)
        _MenuDef('PIN Booking', Icons.lock_clock),

      // Akun
      if (!isFinance) _MenuDef('Pengaturan', Icons.settings),

      _MenuDef('Ganti password', Icons.lock_rounded),

      _MenuDef('Term & Condition', Icons.description),
    ];

    return _wrapContainer(
      child: _buildRow(
        menus
            .map(
              (m) => _item(
                m.title,
                m.icon,
                sub: m.sub,
                isSuperAdminOnly: m.isSuperAdminOnly,
              ),
            )
            .toList(),
        context,
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────
  _HoverMenuItem _item(
    String title,
    IconData icon, {
    List<String>? sub,
    bool isSuperAdminOnly = false,
  }) => _HoverMenuItem(
    title: title,
    icon: icon,
    submenu: sub,
    selectedMenu: selectedMenu,
    onSelected: onMenuSelected,
    isSuperAdminOnly: isSuperAdminOnly,
  );

  Widget _buildRow(List<Widget> items, BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.center,
    children: items
        .map((w) => Padding(padding: const EdgeInsets.only(right: 4), child: w))
        .toList(),
  );

  Widget _wrapContainer({required Widget child}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.grey.withOpacity(0.18),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: child,
  );
}

// ──────────────────────────────────────────────────────────
// Menu Definition Model
// ──────────────────────────────────────────────────────────
class _MenuDef {
  final String title;
  final IconData icon;
  final List<String>? sub;
  final bool isSuperAdminOnly;

  const _MenuDef(
    this.title,
    this.icon, {
    this.sub,
    this.isSuperAdminOnly = false,
  });
}

// ──────────────────────────────────────────────────────────
// HOVER MENU ITEM
// ──────────────────────────────────────────────────────────
class _HoverMenuItem extends StatefulWidget {
  final String title;
  final IconData? icon;
  final List<String>? submenu;
  final String selectedMenu;
  final ValueChanged<String> onSelected;
  final bool isSuperAdminOnly;

  const _HoverMenuItem({
    required this.title,
    this.icon,
    this.submenu,
    required this.selectedMenu,
    required this.onSelected,
    this.isSuperAdminOnly = false,
  });

  @override
  State<_HoverMenuItem> createState() => _HoverMenuItemState();
}

class _HoverMenuItemState extends State<_HoverMenuItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final hasSubmenu = widget.submenu != null && widget.submenu!.isNotEmpty;

    final bool isActive = hasSubmenu
        ? widget.submenu!.contains(widget.selectedMenu)
        : widget.selectedMenu == widget.title;

    final Color activeColor = (_hovering || isActive)
        ? Colors.orange.shade700
        : Colors.black87;

    final Color bgColor = (_hovering || isActive)
        ? Colors.orange.shade50
        : Colors.transparent;

    if (!hasSubmenu) {
      return MouseRegion(
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: TextButton(
            onPressed: () => widget.onSelected(widget.title),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null)
                  Icon(widget.icon, size: 16, color: activeColor),
                const SizedBox(width: 6),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: activeColor,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
                // Badge "SA" untuk super admin only
                if (widget.isSuperAdminOnly) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'SA',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.deepPurple.shade400,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    // With submenu (dropdown)
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: PopupMenuButton<String>(
          onSelected: widget.onSelected,
          offset: const Offset(0, 42),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          elevation: 4,
          color: Colors.white,
          itemBuilder: (_) => widget.submenu!.map((item) {
            final bool sel = widget.selectedMenu == item;
            return PopupMenuItem<String>(
              value: item,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                item,
                style: TextStyle(
                  color: sel ? Colors.orange.shade700 : Colors.black87,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 13.5,
                ),
              ),
            );
          }).toList(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null)
                  Icon(widget.icon, size: 16, color: activeColor),
                const SizedBox(width: 6),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: activeColor,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.arrow_drop_down,
                  color: activeColor.withOpacity(0.7),
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
