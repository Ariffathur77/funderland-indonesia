import 'package:flutter/material.dart';

class HoverMenu extends StatelessWidget {
  final String selectedMenu;
  final Function(String) onMenuSelected;

  const HoverMenu({
    super.key,
    required this.selectedMenu,
    required this.onMenuSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _HoverMenu(
          title: "Dashboard",
          icon: Icons.dashboard,
          selectedMenu: selectedMenu,
          onSelected: onMenuSelected,
        ),
        const SizedBox(width: 20),
        _HoverMenu(
          title: "Event",
          icon: Icons.event,
          submenu: const ["Kategori Event", "Lokasi Event", "Management Event"],
          selectedMenu: selectedMenu,
          onSelected: onMenuSelected,
        ),
        const SizedBox(width: 20),
        _HoverMenu(
          title: "Transaksi",
          icon: Icons.payment,
          submenu: const ["Penjualan Tiket", "Riwayat Penjualan"],
          selectedMenu: selectedMenu,
          onSelected: onMenuSelected,
        ),
        const SizedBox(width: 20),
        _HoverMenu(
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
        const SizedBox(width: 20),
        _HoverMenu(
          title: "Pengguna",
          icon: Icons.people,
          submenu: const ["Level Akses", "Hak Akses"],
          selectedMenu: selectedMenu,
          onSelected: onMenuSelected,
        ),
        const SizedBox(width: 20),
        _HoverMenu(
          title: "Ganti password",
          icon: Icons.lock,
          selectedMenu: selectedMenu,
          onSelected: onMenuSelected,
        ),
        const SizedBox(width: 20),
        _HoverMenu(
          title: "Term & Condition",
          icon: Icons.description,
          selectedMenu: selectedMenu,
          onSelected: onMenuSelected,
        ),
      ],
    );
  }
}

class _HoverMenu extends StatefulWidget {
  final String title;
  final IconData? icon;
  final List<String>? submenu;
  final String selectedMenu;
  final Function(String) onSelected;

  const _HoverMenu({
    required this.title,
    this.icon,
    this.submenu,
    required this.selectedMenu,
    required this.onSelected,
  });

  @override
  State<_HoverMenu> createState() => _HoverMenuState();
}

class _HoverMenuState extends State<_HoverMenu> {
  bool _isHovering = false;
  OverlayEntry? _overlayEntry;
  final LayerLink _layerLink = LayerLink();

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  void _showOverlay(BuildContext context) {
    if (widget.submenu == null || widget.submenu!.isEmpty) return;
    _removeOverlay();

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        width: 200,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: const Offset(0, 40),
          child: MouseRegion(
            onEnter: (_) => setState(() => _isHovering = true),
            onExit: (_) => _removeOverlay(),
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: widget.submenu!
                    .map((item) => _buildSubMenuItem(item))
                    .toList(),
              ),
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
    setState(() => _isHovering = true);
  }

  void _removeOverlay() {
    if (_overlayEntry != null) {
      _overlayEntry?.remove();
      _overlayEntry = null;
      setState(() => _isHovering = false);
    }
  }

  bool get _isMenuActive {
    if (widget.submenu == null || widget.submenu!.isEmpty) {
      return widget.selectedMenu == widget.title;
    }
    return widget.submenu!.contains(widget.selectedMenu);
  }

  @override
  Widget build(BuildContext context) {
    final bool hasSubmenu =
        widget.submenu != null && widget.submenu!.isNotEmpty;
    final Color activeColor = _isHovering || _isMenuActive
        ? Colors.blue
        : Colors.black;

    return CompositedTransformTarget(
      link: _layerLink,
      child: MouseRegion(
        onEnter: (_) => _showOverlay(context),
        onExit: (_) {
          if (hasSubmenu) {
            Future.delayed(const Duration(milliseconds: 100), () {
              if (_overlayEntry != null && !_isHovering) {
                _removeOverlay();
              }
            });
          }
        },
        child: TextButton.icon(
          onPressed: () {
            if (!hasSubmenu) {
              widget.onSelected(widget.title);
            }
          },
          icon: widget.icon != null
              ? Icon(widget.icon, size: 18, color: activeColor)
              : const SizedBox(),
          label: Text(widget.title, style: TextStyle(color: activeColor)),
        ),
      ),
    );
  }

  Widget _buildSubMenuItem(String text) {
    final bool isSelected = widget.selectedMenu == text;

    return Material(
      color: isSelected ? Colors.blue.withOpacity(0.1) : Colors.transparent,
      child: InkWell(
        onTap: () {
          widget.onSelected(text); // Panggil fungsi dari HomePage
          _removeOverlay();
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            text,
            style: TextStyle(color: isSelected ? Colors.blue : Colors.black),
          ),
        ),
      ),
    );
  }
}
