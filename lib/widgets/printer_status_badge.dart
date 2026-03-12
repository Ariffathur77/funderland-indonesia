import 'package:flutter/material.dart';

class PrinterStatusViewModel {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color bg;
  final Color fg;
  final bool showSpinner;

  PrinterStatusViewModel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.bg,
    required this.fg,
    this.showSpinner = false,
  });
}

PrinterStatusViewModel mapPrinterStatus(Map<String, dynamic>? data) {
  final status = (data?['status_code'] ?? '').toString().toUpperCase().trim();
  final msg = (data?['message'] ?? data?['hint'] ?? '').toString();
  final disconnected = data?['disconnected'] == true;
  final paused = data?['paused'] == true;
  final paperOut = data?['paper_out'] == true;

  bool looksLikeAgentDown =
      msg.toLowerCase().contains('agent') &&
          (msg.toLowerCase().contains('tidak aktif') ||
              msg.toLowerCase().contains('offline') ||
              msg.toLowerCase().contains('timeout')) ||
      msg.toLowerCase().contains('menunggu agent');

  // 1) UNKNOWN / menunggu agent
  if (status == 'UNKNOWN' || looksLikeAgentDown) {
    return PrinterStatusViewModel(
      title: 'Menunggu Agent Windows',
      subtitle: msg.isNotEmpty
          ? msg
          : 'Pastikan aplikasi agent berjalan di PC kasir.',
      icon: Icons.wifi_tethering_error_rounded,
      bg: const Color(0xFFFFF8E1),
      fg: const Color(0xFF8D6E63),
      showSpinner: true,
    );
  }

  // 2) ONLINE
  if (status == 'ONLINE') {
    String sub = 'Siap mencetak.';
    if (paused) sub = 'Printer sedang pause.';
    if (paperOut) sub = 'Kertas habis.';
    if (disconnected) sub = 'Kabel/port terputus.';

    return PrinterStatusViewModel(
      title: 'Printer Online',
      subtitle: sub,
      icon: Icons.print_rounded,
      bg: const Color(0xFFE8F5E9),
      fg: const Color(0xFF2E7D32),
    );
  }

  // 3) OFFLINE
  if (status == 'OFFLINE') {
    final subtitle = looksLikeAgentDown
        ? 'PC kasir/Agent tidak aktif.'
        : (msg.isNotEmpty ? msg : 'Printer tidak terhubung / dimatikan.');

    return PrinterStatusViewModel(
      title: looksLikeAgentDown ? 'Agent Offline' : 'Printer Offline',
      subtitle: subtitle,
      icon: looksLikeAgentDown
          ? Icons.cloud_off_rounded
          : Icons.print_disabled_rounded,
      bg: const Color(0xFFFFEBEE),
      fg: const Color(0xFFC62828),
    );
  }

  // 4) ERROR
  if (status == 'ERROR') {
    return PrinterStatusViewModel(
      title: 'Error Printer',
      subtitle: msg.isNotEmpty ? msg : 'Terjadi error pada printer.',
      icon: Icons.error_rounded,
      bg: const Color(0xFFFFF3E0),
      fg: const Color(0xFFEF6C00),
    );
  }

  // fallback
  return PrinterStatusViewModel(
    title: 'Status tidak diketahui',
    subtitle: msg.isNotEmpty ? msg : 'Tidak ada informasi status.',
    icon: Icons.help_rounded,
    bg: const Color(0xFFF5F5F5),
    fg: const Color(0xFF616161),
  );
}

class PrinterStatusCard extends StatelessWidget {
  final Map<String, dynamic>? statusData;
  final VoidCallback? onRefresh;

  const PrinterStatusCard({
    super.key,
    required this.statusData,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final vm = mapPrinterStatus(statusData);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: vm.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: vm.fg.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Icon(vm.icon, color: vm.fg, size: 26),
              if (vm.showSpinner)
                Positioned(
                  right: -4,
                  top: -4,
                  child: SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: vm.fg,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vm.title,
                  style: TextStyle(fontWeight: FontWeight.w800, color: vm.fg),
                ),
                const SizedBox(height: 4),
                Text(
                  vm.subtitle,
                  style: TextStyle(
                    color: vm.fg.withOpacity(0.85),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (onRefresh != null)
            IconButton(
              onPressed: onRefresh,
              icon: Icon(Icons.refresh_rounded, color: vm.fg),
              tooltip: 'Refresh status',
            ),
        ],
      ),
    );
  }
}
