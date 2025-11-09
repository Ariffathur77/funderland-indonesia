// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class HoverMenu extends StatelessWidget {
  final String selectedMenu;
  final Function(String) onMenuSelected;
  final String? userRole; // Add user role parameter

  const HoverMenu({
    super.key,
    required this.selectedMenu,
    required this.onMenuSelected,
    this.userRole,
  });

  @override
  Widget build(BuildContext context) {
    // For cashier role, show transaction submenu and settings menus
    if (userRole?.toLowerCase() == 'kasir') {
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HoverMenuItem(
              title: "Transaksi",
              icon: Icons.payment,
              submenu: ["Penjualan Tiket", "Riwayat Penjualan"],
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
            ),
            const SizedBox(width: 12),
            _HoverMenuItem(
              title: "Pengaturan",
              icon: Icons.settings,
              submenu: ["Pengaturan", "Ganti password", "Term & Condition"],
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
            ),
          ],
        ),
      );
    }

    // For other roles, show all menus
    final menus = [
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
      {
        "title": "Pengguna",
        "icon": Icons.people,
        "submenu": ["Level Akses", "Hak Akses", "Ganti password"],
      },
      {"title": "Device", "icon": Icons.devices_other},
      {"title": "Pengaturan", "icon": Icons.settings},
      {"title": "Term & Condition", "icon": Icons.description},
    ];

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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: menus.map((menu) {
          return Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: _HoverMenuItem(
              title: menu["title"] as String,
              icon: menu["icon"] as IconData?,
              submenu: menu["submenu"] as List<String>?,
              selectedMenu: selectedMenu,
              onSelected: onMenuSelected,
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _HoverMenuItem extends StatefulWidget {
  final String title;
  final IconData? icon;
  final List<String>? submenu;
  final String selectedMenu;
  final Function(String) onSelected;

  const _HoverMenuItem({
    required this.title,
    this.icon,
    this.submenu,
    required this.selectedMenu,
    required this.onSelected,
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
    final Color activeColor = _isHovering || isActive
        ? Theme.of(context).primaryColor
        : Colors.black87;

    if (!hasSubmenu) {
      return MouseRegion(
        onEnter: (_) => setState(() => _isHovering = true),
        onExit: (_) => setState(() => _isHovering = false),
        child: Container(
          decoration: BoxDecoration(
            color: _isHovering || isActive
                ? Colors.orange.shade50
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextButton.icon(
            onPressed: () => widget.onSelected(widget.title),
            icon: widget.icon != null
                ? Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: Icon(widget.icon, size: 18, color: activeColor),
                  )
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
          color: _isHovering || isActive
              ? Colors.orange.shade50
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: PopupMenuButton<String>(
          onSelected: (value) => widget.onSelected(value),
          offset: const Offset(0, 45),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          elevation: 4,
          color: Colors.white,
          itemBuilder: (context) => widget.submenu!.map((item) {
            final bool isSubmenuSelected = widget.selectedMenu == item;
            return PopupMenuItem(
              value: item,
              child: Container(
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
                  Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: Icon(widget.icon, size: 18, color: activeColor),
                  ),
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
