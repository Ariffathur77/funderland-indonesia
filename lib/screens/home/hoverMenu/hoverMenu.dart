import 'package:flutter/material.dart';

class HoverMenuBar extends StatelessWidget {
  const HoverMenuBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        _HoverMenu(title: "Dashboard", icon: Icons.dashboard),
        SizedBox(width: 20),
        _HoverMenu(
          title: "Event",
          icon: Icons.event,
          submenu: ["Kategori Event", "Lokasi Event", "Management Event"],
        ),
        SizedBox(width: 20),
        _HoverMenu(
          title: "Transaksi",
          icon: Icons.payment,
          submenu: ["Penjualan Tiket", "Riwayat Penjualan"],
        ),
        SizedBox(width: 20),
        _HoverMenu(
          title: "Laporan",
          icon: Icons.bar_chart,
          submenu: [
            "Laporan Penjualan",
            "Laporan Per Shift",
            "Laporan Rekap",
            "Laporan Per Kasir",
          ],
        ),
        SizedBox(width: 20),
        _HoverMenu(
          title: "Pengguna",
          icon: Icons.people,
          submenu: ["Level Akses", "Hak Akses"],
        ),
        SizedBox(width: 20),
        _HoverMenu(title: "Ganti password", icon: Icons.lock),
        SizedBox(width: 20),
        _HoverMenu(title: "Term & Condition", icon: Icons.description),
      ],
    );
  }
}

class _HoverMenu extends StatefulWidget {
  final String title;
  final IconData? icon;
  final List<String>? submenu;

  const _HoverMenu({required this.title, this.icon, this.submenu});

  @override
  State<_HoverMenu> createState() => _HoverMenuState();
}

class _HoverMenuState extends State<_HoverMenu> {
  bool _isHovering = false;
  final LayerLink _layerLink = LayerLink();

  static _HoverMenuState? _activeMenu; // Menu yang diklik (tanpa submenu)
  static OverlayEntry? _activeOverlay;

  void _showOverlayMenu(BuildContext context) {
    if (widget.submenu == null || widget.submenu!.isEmpty) return;

    _removeOverlay();

    _activeOverlay = OverlayEntry(
      builder: (context) => Positioned(
        width: 200,
        child: CompositedTransformFollower(
          link: _layerLink,
          offset: const Offset(0, 40),
          showWhenUnlinked: false,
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

    Overlay.of(context).insert(_activeOverlay!);
  }

  void _removeOverlay() {
    _activeOverlay?.remove();
    _activeOverlay = null;
    setState(() => _isHovering = false);
  }

  void _onMenuClicked() {
    // Hanya menu tanpa submenu yang bisa aktif
    if (widget.submenu == null || widget.submenu!.isEmpty) {
      // Unselect menu sebelumnya
      _activeMenu?._deactivate();
      // Set menu ini sebagai aktif
      _activeMenu = this;
      setState(() {});
    }
  }

  void _deactivate() {
    setState(() {}); // hapus warna biru
  }

  bool get _isSelected =>
      _activeMenu == this &&
      (widget.submenu == null || widget.submenu!.isEmpty);

  @override
  Widget build(BuildContext context) {
    final hasSubmenu = widget.submenu != null && widget.submenu!.isNotEmpty;

    return CompositedTransformTarget(
      link: _layerLink,
      child: MouseRegion(
        onEnter: (_) {
          if (hasSubmenu) {
            setState(() => _isHovering = true);
            _showOverlayMenu(context);
          }
        },
        onExit: (_) {
          if (hasSubmenu) {
            Future.delayed(const Duration(milliseconds: 200), () {
              if (!_isHovering) _removeOverlay();
            });
          }
        },
        child: TextButton.icon(
          onPressed: () {
            _onMenuClicked();

            // Simulasi navigasi
            debugPrint("Navigasi ke ${widget.title}");
          },
          icon: widget.icon != null
              ? Icon(
                  widget.icon,
                  size: 18,
                  color: hasSubmenu
                      ? (_isHovering ? Colors.blue : Colors.black)
                      : (_isSelected ? Colors.blue : Colors.black),
                )
              : const SizedBox(),
          label: Text(
            widget.title,
            style: TextStyle(
              color: hasSubmenu
                  ? (_isHovering ? Colors.blue : Colors.black)
                  : (_isSelected ? Colors.blue : Colors.black),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubMenuItem(String text) {
    return InkWell(
      onTap: () {
        debugPrint("Klik $text");
        _removeOverlay();
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Text(text),
      ),
    );
  }
}
