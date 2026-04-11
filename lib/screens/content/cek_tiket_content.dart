import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/models/device.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:google_fonts/google_fonts.dart';

/// =======================================================
/// MODEL — hasil parse response API cek tiket
/// =======================================================
class CekTiketResult {
  final bool isValid; // ticket.status == "available"
  final String customerName; // data.customer_name
  final String customerPhone; // data.customer_phone
  final String orderId; // data.order_id
  final String eventName; // data.details[0].sale_event.name
  final String paymentStatus; // data.payment_status_text
  final String qrCode; // ticket.qr_code (yang di-scan)
  final String? usedAt; // ticket.used_at (jika sudah digunakan)
  final int? eventLocationId; // location id of the event
  final bool isAddOn; // whether this is an add-on
  final Map<String, dynamic>? addOnInfo; // add-on details if isAddOn

  const CekTiketResult({
    required this.isValid,
    required this.customerName,
    required this.customerPhone,
    required this.orderId,
    required this.eventName,
    required this.paymentStatus,
    required this.qrCode,
    this.usedAt,
    this.eventLocationId,
    this.isAddOn = false,
    this.addOnInfo,
  });

  /// Parse dari raw JSON response API
  factory CekTiketResult.fromJson(Map<String, dynamic> json, String scannedQr) {
    // Handle double-nested: response = { data: { data: { customer_name, details } } }
    final outer = json['data'] as Map<String, dynamic>? ?? {};
    // Cek apakah ada nested 'data' lagi
    final data =
        (outer.containsKey('data') ? outer['data'] : outer)
            as Map<String, dynamic>? ??
        {};

    final details = data['details'] as List<dynamic>? ?? [];

    Map<String, dynamic>? foundTicket;
    String eventName = '-';
    int? eventLocationId;
    bool isAddOn = false;

    for (final detail in details) {
      final saleEvent = detail['sale_event'] as Map<String, dynamic>? ?? {};
      eventName = saleEvent['name'] as String? ?? '-';
      eventLocationId = saleEvent['location_id'] as int?;
      final tickets = detail['tickets'] as List<dynamic>? ?? [];
      for (final t in tickets) {
        if (t['qr_code'] == scannedQr) {
          foundTicket = Map<String, dynamic>.from(t);
          break;
        }
      }
      if (foundTicket != null) break;
    }

    // QR tidak ada di tickets → add-on, anggap valid
    if (foundTicket == null && details.isNotEmpty) {
      final saleEvent = details[0]['sale_event'] as Map<String, dynamic>? ?? {};
      eventName = saleEvent['name'] as String? ?? '-';
      eventLocationId = saleEvent['location_id'] as int?;
      isAddOn = true;
      foundTicket = {'qr_code': scannedQr, 'status': 'valid', 'used_at': null};
    }

    final status = foundTicket?['status'] as String? ?? 'used';
    final usedAt = foundTicket?['used_at'] as String?;

    return CekTiketResult(
      isValid: status == 'valid' || status == 'available',
      customerName: data['customer_name'] as String? ?? '-',
      customerPhone: data['customer_phone'] as String? ?? '-',
      orderId: data['order_id'] as String? ?? '-',
      eventName: eventName,
      paymentStatus: data['payment_status_text'] as String? ?? '-',
      qrCode: scannedQr,
      usedAt: usedAt,
      eventLocationId: eventLocationId,
      isAddOn: isAddOn,
      addOnInfo: isAddOn ? foundTicket : null,
    );
  }
}

/// =======================================================
/// CEK TIKET CONTENT (trigger fetch device via BLoC global)
/// =======================================================
class CekTiketContent extends StatefulWidget {
  const CekTiketContent({super.key});

  @override
  State<CekTiketContent> createState() => _CekTiketContentState();
}

class _CekTiketContentState extends State<CekTiketContent> {
  @override
  void initState() {
    super.initState();
    context.read<DeviceBloc>().add(FetchDevices());
  }

  @override
  Widget build(BuildContext context) {
    return const _CekTiketView();
  }
}

/// =======================================================
/// CEK TIKET VIEW
/// =======================================================
class _CekTiketView extends StatefulWidget {
  const _CekTiketView();

  @override
  State<_CekTiketView> createState() => _CekTiketViewState();
}

class _CekTiketViewState extends State<_CekTiketView>
    with SingleTickerProviderStateMixin {
  Device? _selectedDevice;
  final TextEditingController _qrController = TextEditingController();
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isChecking = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _qrController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _onCheck() async {
    final device = _selectedDevice;
    final qr = _qrController.text.trim();

    if (device == null) {
      _showSnack('Pilih device terlebih dahulu', isError: true);
      return;
    }

    if (qr.isEmpty) {
      _showSnack('Masukkan kode QR tiket', isError: true);
      return;
    }

    setState(() => _isChecking = true);

    final apiClient = context.read<AuthBloc>().authRepository.apiClient;
    try {
      final jsonResponse = await apiClient.getBookingByQr(
        apiKey: device.apiKey,
        qrCode: qr,
      );
      final result = CekTiketResult.fromJson(jsonResponse, qr);

      // Check location
      if (result.eventLocationId != null &&
          device.locationId != null &&
          device.locationId != result.eventLocationId) {
        _showSnack('Tiket tidak sesuai lokasi', isError: true);
        setState(() => _isChecking = false);
        return;
      }

      _showResultDialog(result);
    } catch (e) {
      _showSnack('Gagal memverifikasi tiket: ${e.toString()}', isError: true);
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.poppins()),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showResultDialog(CekTiketResult result) {
    final cs = Theme.of(context).colorScheme;
    final isValid = result.isValid;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Handle bar ─────────────────────────────────
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(99),
              ),
            ),

            // ── Status icon ────────────────────────────────
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isValid ? Colors.green.shade50 : Colors.red.shade50,
              ),
              child: Icon(
                isValid ? Icons.check_circle : Icons.cancel,
                size: 40,
                color: isValid ? Colors.green.shade700 : Colors.red.shade600,
              ),
            ),
            const SizedBox(height: 14),

            // ── Title ──────────────────────────────────────
            Text(
              isValid ? 'Tiket Valid!' : 'Tiket Sudah Digunakan!',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isValid ? Colors.green.shade700 : Colors.red.shade600,
              ),
            ),
            const SizedBox(height: 6),

            // ── Subtitle ───────────────────────────────────
            Text(
              isValid
                  ? 'Tiket ini belum digunakan dan dapat digunakan masuk'
                  : 'Tiket ini telah digunakan dan tidak dapat digunakan kembali',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 16),

            // ── Info grid ──────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F8FB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _InfoRow(label: 'Nama', value: result.customerName),
                  _InfoRow(label: 'No. HP', value: result.customerPhone),
                  _InfoRow(label: 'Order ID', value: result.orderId),
                  _InfoRow(label: 'Event', value: result.eventName),
                  _InfoRow(label: 'Pembayaran', value: result.paymentStatus),
                  _InfoRow(label: 'QR Code', value: result.qrCode),
                  _InfoRow(
                    label: 'Status',
                    value: isValid ? 'Belum Digunakan' : 'Sudah Digunakan',
                    valueColor: isValid
                        ? Colors.green.shade700
                        : Colors.red.shade600,
                  ),
                  // Tampilkan waktu penggunaan jika tiket sudah dipakai
                  if (!isValid && result.usedAt != null)
                    _InfoRow(
                      label: 'Digunakan Pada',
                      value: _formatDate(result.usedAt!),
                      valueColor: Colors.red.shade600,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Close button ───────────────────────────────
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: cs.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                child: const Text('Tutup'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Format ISO 8601 → "25 Mar 2026, 00:34"
  String _formatDate(String isoDate) {
    try {
      final dt = DateTime.parse(isoDate).toLocal();
      const months = [
        '',
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des',
      ];
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} ${months[dt.month]} ${dt.year}, $h:$m';
    } catch (_) {
      return isoDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile = ResponsiveHelper.isMobile(context) || isMobileSmall;
    final isDesktop = ResponsiveHelper.isDesktop(context);
    final sizes = AppSizes.of(context);

    final double hPad = isDesktop ? 18 : 14;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FB),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        elevation: 0,
        backgroundColor: cs.surface,
        surfaceTintColor: cs.surface,
        titleSpacing: hPad,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Cek Tiket",
              style: GoogleFonts.poppins(
                fontSize: isMobileSmall ? 16 : 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              "Verifikasi tiket menggunakan QR Code",
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withOpacity(0.70),
              ),
            ),
          ],
        ),
      ),
      body: BlocBuilder<DeviceBloc, DeviceState>(
        builder: (context, state) {
          final isLoadingDevice = state is DeviceLoading;
          final devices = state is DeviceLoaded ? state.devices : <Device>[];
          final hasError = state is DeviceError;

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              hPad,
              isDesktop ? 24 : 16,
              hPad,
              isMobile ? 110 : 32,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ScannerIllustrationCard(
                  pulseAnimation: _pulseAnimation,
                  isChecking: _isChecking,
                ),
                SizedBox(height: sizes.gapMd + 4),
                _FormCard(
                  cs: cs,
                  theme: theme,
                  sizes: sizes,
                  isMobileSmall: isMobileSmall,
                  isMobile: isMobile,
                  isDesktop: isDesktop,
                  devices: devices,
                  selectedDevice: _selectedDevice,
                  isLoadingDevice: isLoadingDevice,
                  hasError: hasError,
                  qrController: _qrController,
                  isChecking: _isChecking,
                  onDeviceChanged: (d) => setState(() => _selectedDevice = d),
                  onRetry: () => context.read<DeviceBloc>().add(FetchDevices()),
                  onCheck: _onCheck,
                  onQrChanged: (_) => setState(() {}),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// =======================================================
/// SCANNER ILLUSTRATION CARD
/// =======================================================
class _ScannerIllustrationCard extends StatelessWidget {
  final Animation<double> pulseAnimation;
  final bool isChecking;

  const _ScannerIllustrationCard({
    required this.pulseAnimation,
    required this.isChecking,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sizes = AppSizes.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(sizes.radius),
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(sizes.radius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cs.primary, cs.primary.withOpacity(0.75)],
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        child: Column(
          children: [
            AnimatedBuilder(
              animation: pulseAnimation,
              builder: (_, __) => Transform.scale(
                scale: isChecking ? pulseAnimation.value : 1.0,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.15),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.30),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    isChecking ? Icons.wifi_tethering : Icons.qr_code_scanner,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isChecking ? "Memverifikasi..." : "Scan & Verifikasi Tiket",
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Pilih device lalu masukkan kode QR tiket untuk dicek",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.white.withOpacity(0.80),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// =======================================================
/// FORM CARD
/// =======================================================
class _FormCard extends StatelessWidget {
  final ColorScheme cs;
  final ThemeData theme;
  final AppSizes sizes;
  final bool isMobileSmall;
  final bool isMobile;
  final bool isDesktop;
  final List<Device> devices;
  final Device? selectedDevice;
  final bool isLoadingDevice;
  final bool hasError;
  final TextEditingController qrController;
  final bool isChecking;
  final ValueChanged<Device?> onDeviceChanged;
  final VoidCallback onRetry;
  final VoidCallback onCheck;
  final ValueChanged<String> onQrChanged;

  const _FormCard({
    required this.cs,
    required this.theme,
    required this.sizes,
    required this.isMobileSmall,
    required this.isMobile,
    required this.isDesktop,
    required this.devices,
    required this.selectedDevice,
    required this.isLoadingDevice,
    required this.hasError,
    required this.qrController,
    required this.isChecking,
    required this.onDeviceChanged,
    required this.onRetry,
    required this.onCheck,
    required this.onQrChanged,
  });

  @override
  Widget build(BuildContext context) {
    final double pad = sizes.cardPadding;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(sizes.radius),
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(sizes.radius),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
          color: cs.surface,
        ),
        padding: EdgeInsets.all(pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FieldLabel(
              icon: Icons.devices,
              label: "Device",
              color: cs.primary,
            ),
            const SizedBox(height: 8),
            _DeviceDropdown(
              cs: cs,
              theme: theme,
              devices: devices,
              selectedDevice: selectedDevice,
              isLoadingDevice: isLoadingDevice,
              hasError: hasError,
              onDeviceChanged: onDeviceChanged,
              onRetry: onRetry,
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 250),
              crossFadeState: selectedDevice != null
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox.shrink(),
              secondChild: selectedDevice != null
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _ApiKeyChip(
                        apiKey: selectedDevice!.apiKey,
                        cs: cs,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            SizedBox(height: sizes.gapMd),
            _FieldLabel(
              icon: Icons.qr_code,
              label: "Kode QR Tiket",
              color: cs.primary,
            ),
            const SizedBox(height: 8),
            _QrTextField(
              cs: cs,
              controller: qrController,
              onChanged: onQrChanged,
              onSubmitted: (_) => onCheck(),
            ),
            SizedBox(height: sizes.gapMd + 4),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: isChecking ? null : onCheck,
                style: FilledButton.styleFrom(
                  backgroundColor: cs.primary,
                  foregroundColor: cs.onPrimary,
                  disabledBackgroundColor: cs.primary.withOpacity(0.55),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                child: isChecking
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: cs.onPrimary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text("Memverifikasi..."),
                        ],
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.verified, size: 20),
                          SizedBox(width: 8),
                          Text("Cek Tiket"),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// =======================================================
/// DEVICE DROPDOWN
/// =======================================================
class _DeviceDropdown extends StatelessWidget {
  final ColorScheme cs;
  final ThemeData theme;
  final List<Device> devices;
  final Device? selectedDevice;
  final bool isLoadingDevice;
  final bool hasError;
  final ValueChanged<Device?> onDeviceChanged;
  final VoidCallback onRetry;

  const _DeviceDropdown({
    required this.cs,
    required this.theme,
    required this.devices,
    required this.selectedDevice,
    required this.isLoadingDevice,
    required this.hasError,
    required this.onDeviceChanged,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoadingDevice) {
      return _FieldShell(
        cs: cs,
        theme: theme,
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: cs.primary,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              "Memuat device...",
              style: GoogleFonts.poppins(
                color: Colors.black.withOpacity(0.45),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    if (hasError) {
      return _FieldShell(
        cs: cs,
        theme: theme,
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 18, color: Colors.red.shade400),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "Gagal memuat device",
                style: GoogleFonts.poppins(
                  color: Colors.red.shade600,
                  fontSize: 14,
                ),
              ),
            ),
            GestureDetector(
              onTap: onRetry,
              child: Text(
                "Coba Lagi",
                style: GoogleFonts.poppins(
                  color: cs.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (devices.isEmpty) {
      return _FieldShell(
        cs: cs,
        theme: theme,
        child: Row(
          children: [
            Icon(
              Icons.devices,
              size: 18,
              color: Colors.black.withOpacity(0.35),
            ),
            const SizedBox(width: 10),
            Text(
              "Tidak ada device tersedia",
              style: GoogleFonts.poppins(
                color: Colors.black.withOpacity(0.45),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.15)),
      ),
      child: DropdownButtonHideUnderline(
        child: ButtonTheme(
          alignedDropdown: true,
          child: DropdownButton<Device>(
            value: selectedDevice,
            isExpanded: true,
            borderRadius: BorderRadius.circular(14),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            hint: Row(
              children: [
                Icon(
                  Icons.devices_rounded,
                  size: 18,
                  color: cs.primary.withOpacity(0.6),
                ),
                const SizedBox(width: 10),
                Text(
                  "Pilih device...",
                  style: GoogleFonts.poppins(
                    color: Colors.black.withOpacity(0.45),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            selectedItemBuilder: (_) => devices
                .map(
                  (d) => Row(
                    children: [
                      Icon(Icons.memory, size: 18, color: cs.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          d.name,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
                .toList(),
            items: devices
                .map(
                  (d) => DropdownMenuItem<Device>(
                    value: d,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          d.name,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        if (d.description.trim().isNotEmpty)
                          Text(
                            d.description.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.black.withOpacity(0.50),
                            ),
                          ),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: onDeviceChanged,
          ),
        ),
      ),
    );
  }
}

/// =======================================================
/// API KEY CHIP (preview)
/// =======================================================
class _ApiKeyChip extends StatelessWidget {
  final String apiKey;
  final ColorScheme cs;

  const _ApiKeyChip({required this.apiKey, required this.cs});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.primary.withOpacity(0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.primary.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Icon(Icons.vpn_key, size: 14, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              apiKey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: cs.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          GestureDetector(
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: apiKey));
            },
            child: Icon(Icons.copy, size: 14, color: cs.primary),
          ),
        ],
      ),
    );
  }
}

/// =======================================================
/// QR TEXT FIELD
/// =======================================================
class _QrTextField extends StatelessWidget {
  final ColorScheme cs;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  const _QrTextField({
    required this.cs,
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.done,
      style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: "Scan atau ketik kode QR...",
        hintStyle: GoogleFonts.poppins(
          color: Colors.black.withOpacity(0.40),
          fontSize: 14,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 10),
          child: Icon(Icons.qr_code, color: cs.primary),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 44),
        suffixIcon: controller.text.trim().isNotEmpty
            ? IconButton(
                icon: Icon(
                  Icons.close,
                  color: Colors.black.withOpacity(0.40),
                  size: 18,
                ),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              )
            : null,
        filled: true,
        fillColor: Colors.black.withOpacity(0.03),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.black.withOpacity(0.10)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.black.withOpacity(0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cs.primary, width: 1.6),
        ),
        isDense: true,
      ),
    );
  }
}

/// =======================================================
/// SHARED HELPERS
/// =======================================================
class _FieldLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _FieldLabel({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.black.withOpacity(0.70),
          ),
        ),
      ],
    );
  }
}

class _FieldShell extends StatelessWidget {
  final ColorScheme cs;
  final ThemeData theme;
  final Widget child;

  const _FieldShell({
    required this.cs,
    required this.theme,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.15)),
      ),
      child: child,
    );
  }
}

/// =======================================================
/// INFO ROW — dipakai di dalam _showResultDialog
/// =======================================================
class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.black45),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: valueColor ?? Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
