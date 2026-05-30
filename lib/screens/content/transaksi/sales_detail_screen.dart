// lib/screens/content/transaksi/sales_detail_screen.dart

import 'dart:convert';

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
import 'package:http/http.dart' as http; // ✅ For PrintNode API
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/repositories/customer_auth_repository.dart';
import 'package:funderland_indonesia/utils/datetime_wib.dart' as wib;
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SalesDetailScreen extends StatefulWidget {
  final String salesId;

  const SalesDetailScreen({super.key, required this.salesId});

  @override
  State<SalesDetailScreen> createState() => _SalesDetailScreenState();
}

class _SalesDetailScreenState extends State<SalesDetailScreen> {
  // Lebih stabil untuk sharePositionOrigin
  final GlobalKey _scaffoldKey = GlobalKey();
  static const String _localAgentBase = 'http://127.0.0.1:8080';

  bool _isStaffLogin = false;

  // =========================================================
  // ✅ LOCATION ID EXTRACTOR (FIX "Location belum terdeteksi")
  // =========================================================
  // Pakai dynamic supaya gak error compile walau field beda-beda di model.
  int _extractLocationIdFrom(dynamic obj) {
    try {
      final d = obj as dynamic;
      final v = d.locationId ?? d.location_id ?? d.currentLocationId ?? 0;
      if (v is int) return v;
      return int.tryParse(v.toString()) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  int _extractLocationIdFromSaleEvent(dynamic saleEvent) {
    try {
      final d = saleEvent as dynamic;
      final v = d.locationId ?? d.location_id ?? 0;
      if (v is int) return v;
      return int.tryParse(v.toString()) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  int _effectiveLocationId({
    required int fromTx,
    required int fromSaleEvent,
    required int fromAuth,
  }) {
    if (fromTx > 0) return fromTx;
    if (fromSaleEvent > 0) return fromSaleEvent;
    return fromAuth;
  }

  // =========================
  // STATUS HELPERS (CONSISTENT)
  // =========================
  bool _isPaid(String status) {
    final s = status.toLowerCase().trim();
    return s.contains('lunas') ||
        s.contains('paid') ||
        s.contains('sudah bayar') ||
        s.contains('settlement') ||
        s.contains('success');
  }

  bool _isPending(String status) {
    final s = status.toLowerCase().trim();
    return s.contains('pending') ||
        s.contains('menunggu') ||
        s.contains('belum bayar') ||
        s.contains('unpaid');
  }

  bool _isFailed(String status) {
    final s = status.toLowerCase().trim();
    return s.contains('failed') ||
        s.contains('gagal') ||
        s.contains('error') ||
        s.contains('deny') ||
        s.contains('expired') ||
        s.contains('cancel');
  }

  bool _hasPhone(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return false;

    // buang selain angka
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');

    // minimal 8 digit biar tidak "0" / "62" doang
    return digits.length >= 8;
  }

  int _safeTicketLineTotal({
    required int qty,
    required int ticketPrice,
    required int compQty,
    required int companionPrice,
    required int apiTotal,
  }) {
    // ✅ Backend total adalah sumber kebenaran
    if (apiTotal > 0) return apiTotal;

    // fallback kalau backend tidak kirim total
    return (qty * ticketPrice) + (compQty * companionPrice);
  }

  // ✅ Fixed: Don't fall back to user phone as it might be the cashier's phone
  // Only return customer phone or empty string if it looks valid
  String _safeCustomerPhone(String? phone) {
    final p = (phone ?? '').trim();
    if (p.isEmpty) return '';
    final digits = p.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 8) return '';
    return p;
  }

  bool _isCashMethod(String? method) {
    final s = (method ?? '').toLowerCase();
    return s.contains('cash') || s.contains('tunai');
  }

  bool _isBookingMidtrans({
    required String? orderId,
    required dynamic id,
    required String? paymentMethod,
  }) {
    final oid = (orderId ?? '').toString().trim().toUpperCase();
    final pid = (id ?? '').toString().trim().toLowerCase();
    final pm = (paymentMethod ?? '').toString().trim().toUpperCase();

    // booking identifier
    final isBookingId =
        oid.startsWith('FN-ORDER-') || pid.startsWith('booking-');
    if (!isBookingId) return false;

    // EXCLUDE POS / CASH / EDC
    final isPosLike =
        pm == 'TUNAI' ||
        pm == 'CASH' ||
        pm == 'NON-TUNAI' ||
        pm == 'NON TUNAI' ||
        pm.contains('EDC') ||
        pm.contains('DEBIT') ||
        pm.contains('KARTU');
    if (isPosLike) return false;

    // MIDTRANS channels
    final isMidtransChannel =
        pm.contains('QRIS') ||
        pm.contains('GOPAY') ||
        pm.contains('GO-PAY') ||
        pm.contains('CREDIT') ||
        pm.contains('CARD') ||
        pm.contains('VA') ||
        pm.contains('VIRTUAL') ||
        pm.contains('BANK') ||
        pm.contains('TRANSFER') ||
        pm.contains('SHOPEE') ||
        pm.contains('DANA') ||
        pm.contains('OVO') ||
        pm.contains('LINKAJA') ||
        pm.contains('ALFAMART') ||
        pm.contains('INDOMARET') ||
        pm.contains('MIDTRANS') ||
        pm.contains('SNAP');

    return isMidtransChannel;
  }

  /// ✅ Untuk booking: gunakan bookingDate (tanggal kunjungan) agar harga WEEKDAY/WEEKEND tepat.
  /// Fallback ke transactionDate kalau bookingDate tidak tersedia.
  DateTime _effectiveTxDate({
    DateTime? bookingDate,
    required DateTime transactionDate,
  }) {
    return bookingDate ?? transactionDate;
  }

  bool _isWeekendBy(DateTime date) {
    final d = wib.toWib(date);
    return d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
  }

  int _fallbackTicketPrice({
    required DateTime effectiveDate,
    required dynamic saleEvent,
  }) {
    // Priority 1: explicit dayType dari saleEvent (kalau backend set)
    final dayType = (saleEvent?.dayType ?? '').toString().toLowerCase().trim();
    final weekendPrice = saleEvent?.weekendPrice ?? 0;
    final weekdayPrice = saleEvent?.price ?? 0;

    if (dayType == 'weekend' && weekendPrice > 0) return weekendPrice;
    if (dayType == 'weekday' && weekdayPrice > 0) return weekdayPrice;

    // Priority 2: gunakan effectiveDate (booking date)
    final isW = _isWeekendBy(effectiveDate);
    if (isW && weekendPrice > 0) return weekendPrice;

    // Default
    return weekdayPrice > 0 ? weekdayPrice : weekendPrice;
  }

  // ✅ Unified cashier display (customer + staff)
  String _displayCashier({
    required String? cashierName,
    required String? checkinCashierName,
    required String? paymentMethod,
    required String? orderId,
    required dynamic id,
  }) {
    String normalize(String v) {
      final s = v.trim();
      if (s.isEmpty) return '';
      final lc = s.toLowerCase();
      if (lc == 'null' || lc == '-') return '';
      if (lc == 'system/auto' || lc == 'system' || lc.startsWith('system/')) {
        return 'System';
      }
      final isShiftLabel =
          lc == 'kasir malam' ||
          lc == 'kasir siang' ||
          lc == 'kasir pagi' ||
          lc.startsWith('kasir ');
      if (isShiftLabel) return '';
      return s;
    }

    // ✅ booking midtrans => Biantika
    if (_isBookingMidtrans(
      orderId: orderId,
      id: id,
      paymentMethod: paymentMethod,
    )) {
      return 'Biantika';
    }

    final cashier = normalize(cashierName ?? '');
    if (cashier.isNotEmpty) return cashier;

    final scan = normalize(checkinCashierName ?? '');
    if (scan.isNotEmpty) return scan;

    return '-';
  }

  // =========================
  // RESPONSIVE
  // =========================
  bool _isDesktopLike(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);
    return device == DeviceSize.desktop || device == DeviceSize.tablet;
  }

  // =========================
  // QR NORMALIZER (UUID ONLY)
  // =========================
  static final RegExp _uuidRegex = RegExp(
    r'([0-9a-fA-F]{8}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{12})',
  );

  // ✅ FIX: benar-benar UUID only (kalau tidak ada UUID => kosong)
  String _uuidOnly(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return '';
    final m = _uuidRegex.firstMatch(s);
    return (m != null) ? (m.group(1) ?? '') : '';
  }

  bool _sendingWa = false;
  bool _printing = false;

  // ✅ Print button for cash transactions
  Widget _printButton({
    required VoidCallback? onPressed,
    String text = 'Cetak Struk',
  }) {
    return ElevatedButton.icon(
      onPressed: _printing ? null : onPressed,
      icon: _printing
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.print),
      label: Text(_printing ? 'Membuka...' : text),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        elevation: 0,
      ),
    );
  }

  // Keep WhatsApp button for non-cash transactions
  Widget _waButton({
    required VoidCallback? onPressed,
    String text = 'Kirim WhatsApp',
  }) {
    return ElevatedButton.icon(
      onPressed: _sendingWa ? null : onPressed,
      icon: _sendingWa
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(FontAwesomeIcons.whatsapp),
      label: Text(_sendingWa ? 'Mengirim...' : text),
      style: ButtonStyle(
        elevation: const MaterialStatePropertyAll(0),
        padding: const MaterialStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        shape: MaterialStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
        foregroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.disabled)) return Colors.white70;
          return Colors.white;
        }),
        backgroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.disabled)) {
            return Colors.grey.shade400;
          }
          return const Color(0xFF25D366);
        }),
      ),
    );
  }

  // =========================
  // FORMATTERS
  // =========================
  final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  final DateFormat _dateFmt = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');

  // ✅ Safe phone - check from customer transaction first
  String _getSafePhoneFromCustomer(CustomerTransaction tx) {
    // Priority: customerPhone field from API (not user phone)
    final p = (tx.customerPhone ?? '').trim();
    if (p.isEmpty) return '';

    // Validate digits
    final digits = p.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 8) return '';

    return p;
  }

  // ✅ Safe customer name - only show if phone exists
  String _getSafeNameFromCustomer(CustomerTransaction tx) {
    final phone = _getSafePhoneFromCustomer(tx);
    if (phone.isEmpty) return '-';

    final name = (tx.displayCustomerName).trim();
    final lc = name.toLowerCase();
    if (name.isEmpty || name == '-' || lc == 'null') return 'Customer';
    return name;
  }

  // ✅ Safe phone for Transaction (staff view) - ONLY show if explicitly set by customer
  String _getSafePhoneFromStaff(Transaction tx) {
    final p = (tx.customerPhone ?? '').trim();
    if (p.isEmpty) return '';

    final digits = p.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 8) return '';

    return p;
  }

  // ✅ Helper method untuk mendapatkan booking ID yang benar untuk WhatsApp API
  String _getBookingId(dynamic obj) {
    try {
      final id = (obj as dynamic).id;
      if (id == null) return '';

      final idStr = id.toString();
      // Jika sudah dalam format booking-xxx, gunakan langsung
      if (idStr.startsWith('booking-')) {
        return idStr;
      }
      // Jika id numerik, buat format booking-xxx
      if (int.tryParse(idStr) != null) {
        return 'booking-$idStr';
      }
      // Jika bukan numerik dan bukan booking format, kembalikan kosong
      return '';
    } catch (_) {
      return '';
    }
  }

  // ✅ Safe customer name for Transaction (staff view) - '-' if no phone
  String _getSafeNameFromStaff(Transaction tx) {
    final phone = _getSafePhoneFromStaff(tx);
    if (phone.isEmpty) return '-';

    final name = (tx.customerName ?? '').trim();
    final lc = name.toLowerCase();
    if (name.isEmpty || name == '-' || lc == 'null') return 'Customer';
    return name;
  }

  // ============================================================
  // ✅ Print QR using PrintNode API (direct HTTP call)
  // Auto-detects agent by IP address - no manual selection needed
  // ============================================================
  // PrintNode API Constants
  static const String _printApiBase = 'https://funderlandindonesia.com';

  // Get API key from SharedPreferences or use default
  static const String _printApiKeyPrefsKey = 'print_api_key';

  static const String _defaultPrintApiKey =
      'pbapi_620b90ea8d01b40d4275a093b87d08f7d8f23a240a6e9607fb4236d0';

  Future<String> _getPrintApiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedKey = prefs.getString(_printApiKeyPrefsKey);
      if (savedKey != null && savedKey.isNotEmpty) {
        return savedKey;
      }
    } catch (e) {
      debugPrint('[PRINT] Error loading API key: $e');
    }
    // Return default API key
    return _defaultPrintApiKey;
  }

  String? _getBearerToken() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        return authState.token;
      }
    } catch (_) {}
    return null;
  }

  // Get current agent info from API (auto-detected by IP)
  Future<Map<String, dynamic>?> _getCurrentAgentInfo() async {
    try {
      final instanceRes = await http
          .get(Uri.parse('$_localAgentBase/api/instance'))
          .timeout(const Duration(seconds: 5));

      if (instanceRes.statusCode != 200) return null;

      final instanceData = jsonDecode(instanceRes.body) as Map<String, dynamic>;
      final instanceId = instanceData['instance_id'] as String?;
      if (instanceId == null || instanceId.isEmpty) return null;

      // ✅ Gunakan API key dari SharedPreferences terlebih dahulu
      final apiKey = await _getPrintApiKey();
      final token = _getBearerToken();
      final headers = <String, String>{
        'Accept': 'application/json',
        'X-Instance-Id': instanceId,
        'X-API-Key': apiKey,
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final agentRes = await http
          .get(
            Uri.parse('$_printApiBase/api/v1/printbridge/agents/my-device'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));

      if (agentRes.statusCode == 401 || agentRes.statusCode == 403) {
        // API key tidak valid - beri instruksi untuk update
        debugPrint(
          '[PRINT] API key tidak valid. Status: ${agentRes.statusCode}',
        );
        return null;
      }

      if (agentRes.statusCode != 200) return null;

      final body = jsonDecode(agentRes.body) as Map<String, dynamic>;
      final ok = body['ok'] as bool? ?? false;
      if (!ok) return null;

      final agent = body['agent'] as Map<String, dynamic>;
      final rawPrinters = agent['printers'] as List? ?? [];

      final printerNames = rawPrinters
          .map((p) {
            if (p is String) return p;
            if (p is Map) return (p['name'] ?? '').toString();
            return p.toString();
          })
          .where((n) => n.isNotEmpty)
          .toList();

      final rawDefault = agent['default_printer'] as String?;
      final effectiveDefault =
          (rawDefault != null &&
              rawDefault.isNotEmpty &&
              printerNames.contains(rawDefault))
          ? rawDefault
          : (printerNames.isNotEmpty ? printerNames.first : null);

      return {
        ...agent,
        'printers': printerNames,
        'default_printer': effectiveDefault,
        'online': agent['online'] == true,
      };
    } catch (e) {
      debugPrint('[PRINT] Error getting agent info: $e');
      return null;
    }
  }

  Future<void> _printWithPrintNode({
    required String orderId,
    required String eventName,
    required List<CustomerTicket> tickets,
    required String customerName,
    String? bookingDate,
    int companionQty = 0,
    int copies = 1,
  }) async {
    final agent = await _getCurrentAgentInfo();

    if (agent == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '❌ Agent printer tidak terdeteksi. Pastikan PrintBridgeAgent sudah terinstall dan berjalan.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final agentName = agent['name'] as String? ?? '';
    final isOnline = agent['online'] == true;
    final defaultPrinter = agent['default_printer'] as String?;

    if (agentName.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ Nama agent tidak ditemukan'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!isOnline) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ Printer agent offline. Pastikan komputer menyala.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (defaultPrinter == null || defaultPrinter.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '⚠️ Printer belum terhubung. Pastikan printer dalam keadaan menyala.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final apiKey = await _getPrintApiKey();

    // Collect all QR data from tickets and add-ons
    final List<Map<String, dynamic>> allQrItems = [];

    // Add QR from tickets
    for (final ticket in tickets) {
      final qrData = ticket.qrCodeSafe.trim();
      if (qrData.isNotEmpty) {
        allQrItems.add({'qr_code': qrData, 'type': 'ticket'});
      }
    }

    // For now, we don't have addOns parameter in this method
    // TODO: Add addOns parameter if needed

    if (allQrItems.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ Tidak ada QR code untuk dicetak.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final List<Map<String, dynamic>> items = [];
    for (int i = 0; i < allQrItems.length; i++) {
      final item = allQrItems[i];
      final cleanQrCode = item['qr_code']
          .replaceAll('(', '')
          .replaceAll(')', '')
          .trim();

      final ticketType = item['type'] == 'ticket'
          ? 'U'
          : 'A'; // U for ticket, A for add-on

      final totalItems = allQrItems.length;
      items.add({
        'qr_code': '($cleanQrCode)',
        'ticket_type': ticketType,
        'ticket_number': '${i + 1}/$totalItems',
      });
    }

    final bDate = bookingDate?.isNotEmpty == true
        ? bookingDate!
        : DateTime.now().toIso8601String().substring(0, 10);

    final token = _getBearerToken();
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-API-Key': apiKey,
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    try {
      final response = await http
          .post(
            Uri.parse('$_printApiBase/api/v1/printbridge/print/multi'),
            headers: headers,
            body: jsonEncode({
              'agent_name': agentName,
              'printer': defaultPrinter,
              'paper': 'qr_5x5cm_centered',
              'copies': copies,
              'event_name': eventName,
              'booking_date': bDate,
              'items': items,
              'options': {
                'page_break_between_items': true,
                'continuous_print': false,
              },
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final result = jsonDecode(response.body);
        final jobId = result['job_id'] as String?;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Print ${allQrItems.length} QR dikirim ke $defaultPrinter'
              '${jobId != null ? " (Job: $jobId)" : ""}',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        final body = jsonDecode(response.body);
        final errorMsg =
            body['error'] ?? body['message'] ?? 'Status ${response.statusCode}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Gagal print: $errorMsg'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint('[PRINT] Error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Error printing: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();

    // ✅ staff detail selalu load
    context.read<SalesHistoryBloc>().add(
      LoadSalesDetail(salesId: widget.salesId),
    );

    // ✅ detect staff login
    try {
      final st = context.read<AuthBloc>().state;
      _isStaffLogin = st is AuthAuthenticated;
    } catch (_) {}

    // ✅ kalau staff login, STOP di sini (jangan load customer view)
    if (_isStaffLogin) return;

    // ✅ baru boleh load customer detail kalau bukan staff
    final customerRepo = context.read<CustomerAuthRepository>();
    final customerBloc = context.read<CustomerSalesHistoryBloc>();

    Future.microtask(() async {
      try {
        final token = await customerRepo.getCustomerToken();
        if (!mounted) return;

        if (token != null && token.trim().isNotEmpty) {
          customerBloc.add(LoadCustomerSalesDetail(salesId: widget.salesId));
        }
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = _isDesktopLike(context);

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Detail Transaksi'),
        centerTitle: !isDesktop,
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
            listener: (context, state) {
              if (state is CustomerDownloadSuccess) {
                final snackBar = SnackBar(
                  elevation: 0,
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: Colors.transparent,
                  content: AwesomeSnackbarContent(
                    title: 'Berhasil!',
                    message: state.message,
                    contentType: ContentType.success,
                  ),
                );
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(snackBar);
                return;
              }

              if (state is CustomerSalesHistoryError) {
                final staffState = context.read<SalesHistoryBloc>().state;
                if (staffState is SalesDetailLoaded) return;

                final snackBar = SnackBar(
                  elevation: 0,
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: Colors.transparent,
                  content: AwesomeSnackbarContent(
                    title: 'Gagal!',
                    message: state.message,
                    contentType: ContentType.failure,
                  ),
                );
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(snackBar);
              }
            },
          ),
        ],
        child: BlocBuilder<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
          builder: (context, customerState) {
            // PRIORITAS 1: Customer detail
            if (customerState is CustomerSalesDetailLoaded) {
              return _buildDetailFromCustomer(
                context,
                customerState.transaction,
              );
            }

            // PRIORITAS 2: Staff fallback
            return BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
              builder: (context, staffState) {
                if (staffState is SalesDetailLoaded) {
                  return _buildDetailFromStaff(context, staffState.transaction);
                }

                if (customerState is CustomerSalesHistoryError &&
                    staffState is SalesHistoryError) {
                  return Center(
                    child: Text(
                      'Error:\n- Customer: ${customerState.message}\n- Staff: ${staffState.message}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                if (staffState is SalesHistoryError) {
                  return Center(child: Text('Error: ${staffState.message}'));
                }

                return const Center(child: CircularProgressIndicator());
              },
            );
          },
        ),
      ),
    );
  }

  // =========================================================
  // CUSTOMER VIEW (ADA tickets/QR)
  // =========================================================
  Widget _buildDetailFromCustomer(
    BuildContext context,
    CustomerTransaction tx,
  ) {
    final isDesktop = _isDesktopLike(context);

    final tickets = tx.allTickets;
    final status = tx.paymentStatus;
    final int total = tx.grandTotal ?? 0;

    final d0 = tx.details.isNotEmpty ? tx.details.first : null;
    final se = d0?.saleEvent;

    final eventName = tx.eventName;

    final isCash = _isCashMethod(tx.paymentMethod);
    final hasPhone = _hasPhone(tx.phoneNumber);
    final paid = _isPaid(status);

    final canShareQr = tickets.any(
      (t) => _uuidOnly(t.qrCodeSafe).trim().isNotEmpty,
    );

    final oid = (tx.orderId ?? tx.id).toString().trim();

    final effectiveDate = _effectiveTxDate(
      bookingDate: tx.bookingDate,
      transactionDate: tx.transactionDate,
    );

    final int totalTicketRp = tx.details.fold<int>(0, (sum, d) {
      int ticketPrice = d.priceAtTransaction;
      if (ticketPrice <= 0) {
        ticketPrice = _fallbackTicketPrice(
          effectiveDate: effectiveDate,
          saleEvent: d.saleEvent,
        );
      }

      int companionPrice = d.companionPriceAtTransaction;
      if (companionPrice <= 0) {
        // Jangan fallback ke ticketPrice!
        // Biarkan 0 atau ambil dari event.companionTicketPrice
        companionPrice = 0;
      }

      final lineTotal = _safeTicketLineTotal(
        qty: d.qty,
        ticketPrice: ticketPrice,
        compQty: d.companionQty,
        companionPrice: companionPrice,
        apiTotal: d.total,
      );

      return sum + lineTotal;
    });

    final phone = _safeCustomerPhone(tx.phoneNumber);

    // ✅ FIX locationId: ambil dari tx/saleEvent dulu, fallback auth
    final auth = context.read<AuthBloc>().state;
    final authLoc = (auth is AuthAuthenticated)
        ? (auth.user.currentLocationId ?? 0)
        : 0;

    final txLoc = _extractLocationIdFrom(tx);
    final seLoc = _extractLocationIdFromSaleEvent(se);
    final locId = _effectiveLocationId(
      fromTx: txLoc,
      fromSaleEvent: seLoc,
      fromAuth: authLoc,
    );

    return _baseScaffold(
      context,
      isDesktop: isDesktop,
      onShareQr: canShareQr ? () => _shareCustomerQRTicketsAsImages(tx) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeaderInfo(
            context,
            isDesktop: isDesktop,
            orderId: oid,
            transactionDateText: _dateFmt.format(wib.toWib(tx.transactionDate)),
            customerName: _getSafeNameFromCustomer(tx),
            customerPhone: phone,
            cashierName: _displayCashier(
              cashierName: tx.cashierName,
              checkinCashierName: tx.checkinCashierName,
              paymentMethod: tx.paymentMethod,
              orderId: tx.orderId,
              id: tx.id,
            ),
            paymentStatus: status,
            paymentMethod: (tx.paymentMethod?.trim().isNotEmpty == true)
                ? tx.paymentMethod!.trim()
                : 'N/A',
          ),
          const SizedBox(height: 16),
          _cardEventInfo(
            context,
            isDesktop: isDesktop,
            eventName: eventName.isNotEmpty ? eventName : '-',
            lokasi: se?.displayLocationName ?? '-',
            alamat: se?.displayAddress ?? '-',
            deskripsi: (se?.description ?? '').trim(),
            hargaTiket: (d0?.priceAtTransaction ?? 0) > 0
                ? d0!.priceAtTransaction
                : _fallbackTicketPrice(
                    effectiveDate: effectiveDate,
                    saleEvent: se,
                  ),
            dayType: _isWeekendBy(effectiveDate) ? 'weekend' : 'weekday',
            qtyUtama: d0?.qty ?? 0,
            qtyPendamping: d0?.companionQty ?? 0,
            totalHargaText: _currency.format(total),
            totalTiketText: tickets.length.toString(),
            usedTicketCount: tx.ticketUsedCount,
            remainingTicketCount: tickets.length - tx.ticketUsedCount,
            totalTicketRp: totalTicketRp,
            grandTotalRp: total,
            orderId: oid,
            showAddOns: true,
            useCustomerToken: true,
            packageName: (tx.packageName ?? '').toString().trim(),
          ),
          const SizedBox(height: 16),
          _cardQrOrInfo(
            context,
            isDesktop: isDesktop,
            tickets: tickets,
            companionQty: tx.details.fold<int>(
              0,
              (sum, d) => sum + (d.companionQty ?? 0),
            ),
            qrHeaderAction: (paid && tx.ticketQRCodes.isNotEmpty)
                ? _qrActionsRow(
                    context: context,
                    isPaid: paid,
                    hasPhone: hasPhone,
                    isCash: isCash,
                    eventName: eventName,
                    purchasedAt: tx.transactionDate,
                    orderId: oid,
                    tickets: tickets,
                    useCustomerToken: true,
                    locationId: locId, // ✅ FIX
                    customerName: _getSafeNameFromCustomer(tx),
                    saleEvent: se,
                    companionQty: tx.details.fold<int>(
                      0,
                      (sum, d) => sum + (d.companionQty ?? 0),
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          Center(
            child: CachedNetworkImage(
              imageUrl: Gambar.logo,
              height: 40,
              placeholder: (_, __) => const SizedBox(height: 40),
              errorWidget: (_, __, ___) =>
                  const Icon(Icons.broken_image, size: 40),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // STAFF VIEW (fallback)
  // =========================================================
  Widget _buildDetailFromStaff(BuildContext context, Transaction tx) {
    final isDesktop = _isDesktopLike(context);

    final status = (tx.paymentStatus).toString();
    final total = tx.grandTotal ?? 0;

    final d0 = tx.details.isNotEmpty ? tx.details.first : null;
    final se = d0?.saleEvent;

    final eventName = tx.eventName;

    final tickets = tx.allTickets;
    final canShareQr = tickets.any(
      (t) => _uuidOnly(t.qrCodeSafe).trim().isNotEmpty,
    );

    final isCash = _isCashMethod(tx.paymentMethod);
    final hasPhone = _hasPhone(tx.customerPhone);
    final paid = _isPaid(status);

    final oid = (tx.orderId ?? tx.id).toString().trim();
    final addOnsKey = (tx.id).toString().trim();

    final effectiveDate = _effectiveTxDate(
      bookingDate: tx.bookingDate,
      transactionDate: tx.transactionDate,
    );

    final totalTicketRp = tx.details.fold<int>(0, (sum, d) {
      int ticketPrice = d.priceAtTransaction;
      if (ticketPrice <= 0) {
        ticketPrice = _fallbackTicketPrice(
          effectiveDate: effectiveDate,
          saleEvent: d.saleEvent,
        );
      }

      int companionPrice = d.companionPriceAtTransaction;
      if (companionPrice <= 0) {
        companionPrice = 0; // ← ubah dari ticketPrice ke 0
      }

      final lineTotal = _safeTicketLineTotal(
        qty: d.qty,
        ticketPrice: ticketPrice,
        compQty: d.companionQty,
        companionPrice: companionPrice,
        apiTotal: d.total,
      );

      return sum + lineTotal;
    });

    final phone = _safeCustomerPhone(tx.customerPhone);

    // ✅ FIX locationId: ambil dari tx/saleEvent dulu, fallback auth
    final auth = context.read<AuthBloc>().state;
    final authLoc = (auth is AuthAuthenticated)
        ? (auth.user.currentLocationId ?? 0)
        : 0;

    final txLoc = _extractLocationIdFrom(tx);
    final seLoc = _extractLocationIdFromSaleEvent(se);
    final locId = _effectiveLocationId(
      fromTx: txLoc,
      fromSaleEvent: seLoc,
      fromAuth: authLoc,
    );

    return _baseScaffold(
      context,
      isDesktop: isDesktop,
      onShareQr: canShareQr ? () => _shareStaffTicketsAsImages(tx) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeaderInfo(
            context,
            isDesktop: isDesktop,
            orderId: oid,
            transactionDateText: _dateFmt.format(wib.toWib(tx.transactionDate)),
            customerName: _getSafeNameFromStaff(tx),
            customerPhone: phone,
            cashierName: _displayCashier(
              cashierName: tx.cashierName,
              checkinCashierName: tx.checkinCashierName,
              paymentMethod: tx.paymentMethod,
              orderId: tx.orderId,
              id: tx.id,
            ),
            paymentStatus: status,
            paymentMethod: (tx.paymentMethod?.trim().isNotEmpty == true)
                ? tx.paymentMethod!.trim()
                : 'N/A',
          ),
          const SizedBox(height: 16),
          _cardEventInfo(
            context,
            isDesktop: isDesktop,
            eventName: eventName.isNotEmpty ? eventName : '-',
            lokasi: se?.displayLocationName ?? '-',
            alamat: se?.displayAddress ?? '-',
            deskripsi: (se?.description ?? '').trim(),
            hargaTiket: (d0?.priceAtTransaction ?? 0) > 0
                ? d0!.priceAtTransaction
                : _fallbackTicketPrice(
                    effectiveDate: effectiveDate,
                    saleEvent: se,
                  ),
            dayType: _isWeekendBy(effectiveDate) ? 'weekend' : 'weekday',
            qtyUtama: d0?.qty ?? 0,
            qtyPendamping: d0?.companionQty ?? 0,
            totalHargaText: _currency.format(total),
            totalTiketText: tx.totalTicketCount.toString(),
            usedTicketCount: tx.usedTicketCount,
            remainingTicketCount: tx.remainingTicketCount,
            totalTicketRp: totalTicketRp,
            grandTotalRp: total,
            orderId: addOnsKey,
            showAddOns: true,
            useCustomerToken: false,
            packageName: (tx.packageName ?? '').toString().trim(),
          ),
          const SizedBox(height: 16),
          _cardQrOrInfo(
            context,
            isDesktop: isDesktop,
            tickets: tickets,
            addOns: tx.addOns,
            companionQty: tx.details.fold<int>(
              0,
              (sum, d) => sum + (d.companionQty ?? 0),
            ),
            qrHeaderAction: paid
                ? _qrActionsRow(
                    context: context,
                    isPaid: paid,
                    hasPhone: hasPhone,
                    isCash: isCash,
                    eventName: eventName,
                    purchasedAt: tx.transactionDate,
                    orderId: oid,
                    tickets: tickets,
                    useCustomerToken: false,
                    locationId: locId, // ✅ FIX
                    addOns: tx.addOns,
                    customerName: _getSafeNameFromStaff(tx),
                    saleEvent: se,
                    companionQty: tx.details.fold<int>(
                      0,
                      (sum, d) => sum + (d.companionQty ?? 0),
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          Center(
            child: CachedNetworkImage(
              imageUrl: Gambar.logo,
              height: 40,
              placeholder: (_, __) => const SizedBox(height: 40),
              errorWidget: (_, __, ___) =>
                  const Icon(Icons.broken_image, size: 40),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // Actions row (FIX: Cetak hanya CASH, WA hanya NON-CASH)
  // =========================================================
  Widget _qrActionsRow({
    required BuildContext context,
    required bool isPaid,
    required bool hasPhone,
    required bool isCash,
    required String eventName,
    required DateTime purchasedAt,
    required String orderId,
    required List<CustomerTicket> tickets,
    required bool useCustomerToken,
    required int locationId, // ✅ parameter dipakai beneran
    List<Map<String, dynamic>>? addOns,
    String? customerName, // ✅ ADD: customer name for printing
    CustomerSaleEvent? saleEvent, // ✅ ADD: sale event for printing
    int companionQty = 0, // ✅ ADD: jumlah tiket pendamping
  }) {
    if (!isPaid) return const SizedBox.shrink();

    final showPrint = isCash || !hasPhone;
    final showWa = hasPhone;

    Future<void> doPrint() async {
      final oid = orderId.trim();
      if (oid.isEmpty) return;

      // ✅ Set loading state
      setState(() => _printing = true);

      try {
        // ✅ Print QR with full transaction data
        await _printWithPrintNode(
          orderId: oid,
          eventName: eventName,
          tickets: tickets,
          customerName: customerName ?? 'Customer',
          companionQty: companionQty,
        );
      } finally {
        if (mounted) setState(() => _printing = false);
      }
    }

    Future<void> doSendWa() async {
      final messenger = ScaffoldMessenger.of(context);
      final apiClient = context.read<ApiClient>();
      final bookingRepo = BookingRepository(apiClient: apiClient);

      if (orderId.trim().isEmpty) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('❌ order_id tidak tersedia'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() => _sendingWa = true);
      try {
        // Use the transaction ID from the order ID for WhatsApp sending
        final transactionId = orderId.trim();
        await bookingRepo.sendWhatsappReceipt(transactionId);

        if (!mounted) return;
        messenger.showSnackBar(
          const SnackBar(
            content: Text('✅ Berhasil kirim ulang QR ke WhatsApp'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text('❌ Gagal kirim WA: $e'),
            backgroundColor: Colors.red,
          ),
        );
      } finally {
        if (mounted) setState(() => _sendingWa = false);
      }
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showPrint)
          _printButton(text: 'Cetak', onPressed: () async => doPrint()),
        if (showPrint && showWa) const SizedBox(width: 10),
        if (showWa)
          _waButton(text: 'Kirim WA', onPressed: () async => doSendWa()),
      ],
    );
  }

  // =========================================================
  // BASE LAYOUT (+ optional Share button)
  // =========================================================
  Widget _baseScaffold(
    BuildContext context, {
    required bool isDesktop,
    required Widget child,
    VoidCallback? onShareQr,
  }) {
    final device = ResponsiveHelper.deviceSize(context);

    final padH = switch (device) {
      DeviceSize.desktop => 34.0,
      DeviceSize.tablet => 26.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.mobileSmall => 14.0,
    };

    final padV = switch (device) {
      DeviceSize.desktop => 28.0,
      DeviceSize.tablet => 22.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.mobileSmall => 14.0,
    };

    final bottomPad = onShareQr != null ? 110.0 : 24.0;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary.withOpacity(0.05),
            Colors.white,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padH, padV, padH, bottomPad),
            child: SizedBox(width: double.infinity, child: child),
          ),
          if (onShareQr != null)
            Positioned(
              right: padH,
              bottom: padV,
              child: FloatingActionButton.extended(
                onPressed: onShareQr,
                icon: const Icon(Icons.share),
                label: const Text('Share QR'),
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================
  // CARDS
  // =========================================================
  Widget _cardHeaderInfo(
    BuildContext context, {
    required bool isDesktop,
    required String orderId,
    required String transactionDateText,
    required String customerName,
    required String customerPhone,
    required String cashierName,
    required String paymentStatus,
    required String paymentMethod,
  }) {
    final device = ResponsiveHelper.deviceSize(context);

    final titleSize = switch (device) {
      DeviceSize.desktop => 20.0,
      DeviceSize.tablet => 19.0,
      DeviceSize.mobile => 18.0,
      DeviceSize.mobileSmall => 17.0,
    };

    final pad = switch (device) {
      DeviceSize.desktop => 22.0,
      DeviceSize.tablet => 20.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.mobileSmall => 14.0,
    };

    return SizedBox(
      width: double.infinity,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          padding: EdgeInsets.all(pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Icon(
                      Icons.receipt_long,
                      color: Colors.blue.shade700,
                      size: isDesktop ? 24 : 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Informasi Transaksi',
                      textAlign: TextAlign.left,
                      style: GoogleFonts.poppins(
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                        color: Colors.grey.shade900,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoTile(
                            'Order ID',
                            orderId.isNotEmpty ? orderId : '-',
                          ),
                          _infoTile('Tanggal Transaksi', transactionDateText),
                          _infoTile(
                            'Nama Customer',
                            (customerPhone.trim().isNotEmpty)
                                ? customerName
                                : '-',
                          ),
                          if (customerPhone.trim().isNotEmpty)
                            _infoTile('No. HP Customer', customerPhone),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoTile(
                            'Nama Kasir',
                            cashierName.isNotEmpty ? cashierName : '-',
                          ),
                          _infoTileWidget(
                            'Status Pembayaran',
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildPaymentStatusBadge(paymentStatus),
                            ),
                          ),
                          _infoTile(
                            'Metode Pembayaran',
                            paymentMethod.isNotEmpty ? paymentMethod : 'N/A',
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoTile('Order ID', orderId.isNotEmpty ? orderId : '-'),
                    _infoTile('Tanggal Transaksi', transactionDateText),
                    _infoTile(
                      'Nama Customer',
                      (customerPhone.trim().isNotEmpty) ? customerName : '-',
                    ),
                    if (customerPhone.trim().isNotEmpty)
                      _infoTile('No. HP Customer', customerPhone),
                    _infoTile(
                      'Nama Kasir',
                      cashierName.isNotEmpty ? cashierName : '-',
                    ),
                    _infoTileWidget(
                      'Status Pembayaran',
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _buildPaymentStatusBadge(paymentStatus),
                      ),
                    ),
                    _infoTile(
                      'Metode Pembayaran',
                      paymentMethod.isNotEmpty ? paymentMethod : 'N/A',
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardEventInfo(
    BuildContext context, {
    required bool isDesktop,
    required String eventName,
    required String totalHargaText,
    required String totalTiketText,
    required String lokasi,
    required String alamat,
    required String deskripsi,
    required int hargaTiket,
    required int qtyUtama,
    required int qtyPendamping,
    required int usedTicketCount,
    required int remainingTicketCount,
    required int totalTicketRp,
    required int grandTotalRp,
    String dayType = 'weekday',
    String? orderId,
    bool showAddOns = false,
    bool useCustomerToken = false,
    String packageName = '',
  }) {
    final device = ResponsiveHelper.deviceSize(context);

    final titleSize = switch (device) {
      DeviceSize.desktop => 20.0,
      DeviceSize.tablet => 19.0,
      DeviceSize.mobile => 18.0,
      DeviceSize.mobileSmall => 17.0,
    };

    final pad = switch (device) {
      DeviceSize.desktop => 22.0,
      DeviceSize.tablet => 20.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.mobileSmall => 14.0,
    };

    final isWeekend = dayType.toLowerCase() == 'weekend';
    final priceLabel = isWeekend
        ? 'Harga Tiket Weekend'
        : 'Harga Tiket Weekday';

    final parsedQty = int.tryParse(totalTiketText.trim()) ?? 0;
    final totalTicketsQty = parsedQty > 0
        ? parsedQty
        : (usedTicketCount + remainingTicketCount);

    return SizedBox(
      width: double.infinity,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          padding: EdgeInsets.all(pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.shade100),
                    ),
                    child: Icon(
                      Icons.event,
                      color: Colors.green.shade700,
                      size: isDesktop ? 24 : 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Detail Event',
                      textAlign: TextAlign.left,
                      style: GoogleFonts.poppins(
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                        color: Colors.grey.shade900,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _infoTile('Nama Event', eventName.isNotEmpty ? eventName : '-'),
              _infoTile('Lokasi', lokasi.trim().isNotEmpty ? lokasi : '-'),
              _infoTile('Alamat', alamat.trim().isNotEmpty ? alamat : '-'),
              if (deskripsi.trim().isNotEmpty)
                _infoTile('Deskripsi', deskripsi),
              if (hargaTiket > 0)
                _infoTile(priceLabel, _currency.format(hargaTiket)),
              if (qtyUtama > 0 || qtyPendamping > 0) ...[
                _infoTile('Qty Tiket Utama', qtyUtama.toString()),
                _infoTile('Qty Pendamping', qtyPendamping.toString()),
              ],
              _infoTile('Total Tiket (Qty)', totalTicketsQty.toString()),
              _infoTile('Total Tiket (Rp)', _currency.format(totalTicketRp)),
              _infoTile('Tiket Sudah Scan', usedTicketCount.toString()),
              _infoTile('Tiket Belum Scan', remainingTicketCount.toString()),

              // ✅ Add-ons (customer/staff)
              if (showAddOns && (orderId ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildSelectedAddOnsSection(
                  context,
                  orderId!.trim(),
                  ticketTotalRp: totalTicketRp,
                  grandTotalRp: grandTotalRp, // ✅ dari API
                  useCustomerToken: useCustomerToken,
                  packageName: packageName,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ✅ Build selected add-ons section (FIX: Grand Total tidak double)
  Widget _buildSelectedAddOnsSection(
    BuildContext context,
    String orderId, {
    required int ticketTotalRp,
    required int grandTotalRp,
    required bool useCustomerToken,
    String packageName = '',
  }) {
    return FutureBuilder<
      ({List<Map<String, dynamic>> items, String packageName})
    >(
      future: _fetchSelectedAddOnsWithPackage(
        orderId,
        useCustomerToken: useCustomerToken,
      ),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(
                  'Memuat add-ons...',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          );
        }
        if (snap.hasError) return const SizedBox.shrink();

        final result = snap.data;
        if (result == null || result.items.isEmpty)
          return const SizedBox.shrink();

        final items = result.items;
        // ✅ Gunakan packageName dari caller kalau result tidak punya
        final effectivePackageName = result.packageName.isNotEmpty
            ? result.packageName
            : packageName;

        int addOnGrand = 0;
        for (final it in items) {
          addOnGrand += _intFromJson(it['total']);
        }

        final int ticketWithoutAddOns = (grandTotalRp - addOnGrand) > 0
            ? (grandTotalRp - addOnGrand)
            : ticketTotalRp;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 24),
            Text(
              'Add-Ons Dipilih',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 10),

            // ✅ Nama paket — langsung dari record terpisah, tidak via _package_name
            if (packageName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.shade100),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.card_giftcard,
                        size: 16,
                        color: Colors.blue.shade700,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Paket: ',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue.shade700,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          packageName,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.blue.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            ...items.map((it) {
              final name = (it['name'] ?? '-').toString();
              final qty = _intFromJson(it['qty']);
              final price = _intFromJson(it['price_at_transaction']) > 0
                  ? _intFromJson(it['price_at_transaction'])
                  : _intFromJson(it['base_price']);
              final total = _intFromJson(it['total']);

              final right = (qty > 0)
                  ? '${qty}x ${_currency.format(price)} = ${_currency.format(total)}'
                  : _currency.format(total > 0 ? total : price);

              return _infoTile(qty > 0 ? '$name (x$qty)' : name, right);
            }),

            if (addOnGrand > 0) ...[
              const SizedBox(height: 6),
              _infoTile('Total Add-Ons', _currency.format(addOnGrand)),
              _infoTile(
                'Total Tiket (Tanpa Add-Ons)',
                _currency.format(ticketWithoutAddOns),
              ),
              _infoTile('Grand Total', _currency.format(grandTotalRp)),
            ],
          ],
        );
      },
    );
  }

  // Future<List<Map<String, dynamic>>> _fetchSelectedAddOns(
  //   String salesId, {
  //   required bool useCustomerToken,
  // }) async {
  //   try {
  //     final apiClient = context.read<ApiClient>();

  //     String path;
  //     final sidRaw = salesId.trim();
  //     if (sidRaw.isEmpty) return [];

  //     final sid = sidRaw.toLowerCase();

  //     if (sid.startsWith('booking-')) {
  //       final parts = sid.split('-');
  //       if (parts.length < 2) return [];
  //       final bookingId = int.tryParse(parts[1]);
  //       if (bookingId == null) return [];
  //       path = '/transactions/booking-$bookingId/add-ons';
  //     } else {
  //       final txId = int.tryParse(sidRaw);
  //       if (txId == null) return [];
  //       path = '/transactions/$txId/add-ons';
  //     }

  //     final res = await apiClient.get(path, useCustomerToken: useCustomerToken);

  //     dynamic data = res;
  //     if (res is Map && res['data'] != null) data = res['data'];

  //     // booking response: { booking_id, add_on_total, add_ons: [] }
  //     if (data is Map && data['add_ons'] is List) {
  //       final list = data['add_ons'] as List;
  //       final packageName = (data['package_name'] ?? '').toString().trim();
  //       return list.whereType<Map>().map((e) {
  //         final item = Map<String, dynamic>.from(
  //           e.map((k, v) => MapEntry(k.toString(), v)),
  //         );
  //         if (packageName.isNotEmpty) {
  //           item['_package_name'] = packageName; // ✅ OK: Map sudah modifiable
  //         }
  //         return item;
  //       }).toList();
  //     }

  //     // pos response: List[]
  //     if (data is List) {
  //       return data
  //           .whereType<Map>()
  //           .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
  //           .toList();
  //     }

  //     return [];
  //   } catch (_) {
  //     return [];
  //   }
  // }

  Future<({List<Map<String, dynamic>> items, String packageName})>
  _fetchSelectedAddOnsWithPackage(
    String salesId, {
    required bool useCustomerToken,
    String packageName = '', // ✅ TAMBAH: diteruskan dari caller
  }) async {
    try {
      final apiClient = context.read<ApiClient>();
      final sidRaw = salesId.trim();
      if (sidRaw.isEmpty)
        return (items: <Map<String, dynamic>>[], packageName: packageName);

      final sid = sidRaw.toLowerCase();
      String path;

      if (sid.startsWith('booking-')) {
        final parts = sid.split('-');
        if (parts.length < 2)
          return (items: <Map<String, dynamic>>[], packageName: packageName);
        final bookingId = int.tryParse(parts[1]);
        if (bookingId == null)
          return (items: <Map<String, dynamic>>[], packageName: packageName);
        path = '/transactions/booking-$bookingId/add-ons';
      } else {
        final txId = int.tryParse(sidRaw);
        if (txId == null)
          return (items: <Map<String, dynamic>>[], packageName: packageName);
        path = '/transactions/$txId/add-ons';
      }

      final res = await apiClient.get(path, useCustomerToken: useCustomerToken);

      dynamic data = res;
      if (res is Map && res['data'] != null) data = res['data'];

      if (data is Map && data['add_ons'] is List) {
        final list = data['add_ons'] as List;
        // ✅ Coba baca dari response add-ons juga, fallback ke packageName dari caller
        final pkgFromResponse = (data['package_name'] ?? '').toString().trim();
        final effectivePkg = pkgFromResponse.isNotEmpty
            ? pkgFromResponse
            : packageName;
        final items = list
            .whereType<Map>()
            .map(
              (e) => Map<String, dynamic>.from(
                e.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList();
        return (items: items, packageName: effectivePkg);
      }

      if (data is List) {
        final items = data
            .whereType<Map>()
            .map(
              (e) => Map<String, dynamic>.from(
                e.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList();
        return (items: items, packageName: packageName);
      }

      return (items: <Map<String, dynamic>>[], packageName: packageName);
    } catch (e) {
      debugPrint('[ADDONS] Error: $e');
      return (items: <Map<String, dynamic>>[], packageName: packageName);
    }
  }

  int _intFromJson(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  List<CustomerTicket> _getMainTickets(List<CustomerTicket> tickets) {
    return tickets.where((t) => t.isRegular).toList();
  }

  List<CustomerTicket> _getCompanionTickets(List<CustomerTicket> tickets) {
    return tickets.where((t) => t.isCompanion).toList();
  }

  bool _hasCompanionTickets(List<CustomerTicket> tickets) {
    return tickets.any((t) => t.isCompanion);
  }

  // Tidak dipakai lagi tapi biarkan saja untuk safety
  bool _isCompanionTicketByQr(CustomerTicket ticket) {
    final rawQr = ticket.qrCodeSafe.toUpperCase();
    return rawQr.contains('COMPANION') || rawQr.contains('PENDAMPING');
  }

  Widget _cardQrOrInfo(
    BuildContext context, {
    required bool isDesktop,
    required List<CustomerTicket> tickets,
    List<Map<String, dynamic>>? addOns,
    Widget? qrHeaderAction,
    int companionQty = 0,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final pad = switch (device) {
      DeviceSize.desktop => 22.0,
      DeviceSize.tablet => 20.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.mobileSmall => 14.0,
    };

    // Pisahkan tiket utama dan pendamping
    final mainTickets = _getMainTickets(tickets);
    final companionTickets = _getCompanionTickets(tickets);

    // Collect add-on QR items
    final List<Map<String, dynamic>> addOnQrItems = [];
    if (addOns != null) {
      for (final addOn in addOns) {
        final qrCode = (addOn['qr_code'] ?? '').toString().trim();
        final name = (addOn['name'] ?? 'Add-On').toString();
        if (qrCode.isNotEmpty) {
          final status = (addOn['status'] ?? 'available').toString();
          addOnQrItems.add({
            'qr_code': qrCode,
            'type': 'addon',
            'name': name,
            'status': status, // ✅
          });
        }
      }
    }

    final bool hasMain = mainTickets.isNotEmpty;
    final bool hasCompanion = companionTickets.isNotEmpty;
    final bool hasAddOns = addOnQrItems.isNotEmpty;

    if (!hasMain && !hasCompanion && !hasAddOns) {
      return SizedBox(
        width: double.infinity,
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade200),
            ),
            padding: EdgeInsets.all(pad),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(Icons.info_outline, color: Colors.orange.shade700),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'QR belum tersedia untuk transaksi ini.',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Section 1: Tiket Utama ──
        if (hasMain)
          _cardQrSection(
            context,
            isDesktop: isDesktop,
            tickets: mainTickets,
            qrHeaderAction: qrHeaderAction,
            sectionTitle: 'QR Code Tiket Utama',
            isCompanionSection: false,
          ),

        // ── Section 2: Tiket Pendamping ──
        if (hasCompanion) ...[
          const SizedBox(height: 16),
          _cardQrSection(
            context,
            isDesktop: isDesktop,
            tickets: companionTickets,
            qrHeaderAction: null, // tombol aksi cukup di section utama
            sectionTitle: 'QR Code Tiket Pendamping',
            isCompanionSection: true,
          ),
        ],

        // ── Section 3: Add-Ons ──
        if (hasAddOns) ...[
          const SizedBox(height: 16),
          _cardQrSectionAll(
            context,
            isDesktop: isDesktop,
            qrItems: addOnQrItems,
            qrHeaderAction: null,
            sectionTitle: 'QR Code Add-Ons',
          ),
        ],
      ],
    );
  }

  Widget _cardQrSectionAll(
    BuildContext context, {
    required bool isDesktop,
    required List<Map<String, dynamic>> qrItems,
    Widget? qrHeaderAction,
    String sectionTitle = 'QR Code Tiket & Add-Ons',
  }) {
    final device = ResponsiveHelper.deviceSize(context);

    final titleSize = switch (device) {
      DeviceSize.desktop => 20.0,
      DeviceSize.tablet => 19.0,
      DeviceSize.mobile => 18.0,
      DeviceSize.mobileSmall => 17.0,
    };

    final pad = switch (device) {
      DeviceSize.desktop => 22.0,
      DeviceSize.tablet => 20.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.mobileSmall => 14.0,
    };

    return SizedBox(
      width: double.infinity,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          padding: EdgeInsets.all(pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.purple.shade100),
                    ),
                    child: Icon(
                      Icons.qr_code,
                      color: Colors.purple.shade700,
                      size: isDesktop ? 24 : 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      sectionTitle,
                      textAlign: TextAlign.left,
                      style: GoogleFonts.poppins(
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                        color: Colors.grey.shade900,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  if (qrHeaderAction != null) ...[
                    const SizedBox(width: 10),
                    FittedBox(child: qrHeaderAction),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              _qrGridAll(context: context, qrItems: qrItems),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardQrSection(
    BuildContext context, {
    required bool isDesktop,
    required List<CustomerTicket> tickets,
    Widget? qrHeaderAction,
    String sectionTitle = 'QR Code Tiket Masuk',
    bool isCompanionSection = false,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final _qrHeaderAction = qrHeaderAction;

    final titleSize = switch (device) {
      DeviceSize.desktop => 20.0,
      DeviceSize.tablet => 19.0,
      DeviceSize.mobile => 18.0,
      DeviceSize.mobileSmall => 17.0,
    };

    final pad = switch (device) {
      DeviceSize.desktop => 22.0,
      DeviceSize.tablet => 20.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.mobileSmall => 14.0,
    };

    // ✅ Warna berbeda untuk section companion
    final iconColor = isCompanionSection
        ? Colors.orange.shade700
        : Colors.purple.shade700;
    final iconBgColor = isCompanionSection
        ? Colors.orange.shade50
        : Colors.purple.shade50;
    final iconBorderColor = isCompanionSection
        ? Colors.orange.shade100
        : Colors.purple.shade100;

    return SizedBox(
      width: double.infinity,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          padding: EdgeInsets.all(pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: iconBorderColor),
                    ),
                    child: Icon(
                      isCompanionSection ? Icons.person : Icons.qr_code,
                      color: iconColor,
                      size: isDesktop ? 24 : 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      sectionTitle,
                      textAlign: TextAlign.left,
                      style: GoogleFonts.poppins(
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                        color: Colors.grey.shade900,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  if (_qrHeaderAction != null) ...[
                    const SizedBox(width: 10),
                    FittedBox(child: _qrHeaderAction),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              _qrGrid(
                context: context,
                tickets: tickets,
                isCompanionSection: isCompanionSection,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qrGridAll({
    required BuildContext context,
    required List<Map<String, dynamic>> qrItems,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final w = MediaQuery.of(context).size.width;

    int crossAxisCount = switch (device) {
      DeviceSize.desktop => 3,
      DeviceSize.tablet => 2,
      DeviceSize.mobileSmall => 1,
      DeviceSize.mobile => (w < 380 ? 1 : 2),
    };

    final spacing = switch (device) {
      DeviceSize.desktop => 18.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.mobile => 12.0,
      DeviceSize.mobileSmall => 12.0,
    };

    final targetHeight = switch (device) {
      DeviceSize.desktop => 320.0,
      DeviceSize.tablet => 305.0,
      DeviceSize.mobileSmall => 360.0,
      DeviceSize.mobile => (crossAxisCount == 1 ? 360.0 : 315.0),
    };

    return LayoutBuilder(
      builder: (context, c) {
        final totalSpacing = spacing * (crossAxisCount - 1);
        final cardWidth = (c.maxWidth - totalSpacing) / crossAxisCount;
        final childAspectRatio = cardWidth / targetHeight;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: childAspectRatio,
          ),
          itemCount: qrItems.length,
          itemBuilder: (_, i) {
            final item = qrItems[i];
            final qrData = item['qr_code'] as String;
            final name = item['name'] as String;
            final type = item['type'] as String;
            final status = (item['status'] ?? 'available').toString();
            return _buildQRCardAll(
              context,
              qrData,
              name,
              type: type,
              status: status,
            );
          },
        );
      },
    );
  }

  Widget _qrGrid({
    required BuildContext context,
    required List<CustomerTicket> tickets,
    bool isCompanionSection = false,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final w = MediaQuery.of(context).size.width;

    int crossAxisCount = switch (device) {
      DeviceSize.desktop => 3,
      DeviceSize.tablet => 2,
      DeviceSize.mobileSmall => 1,
      DeviceSize.mobile => (w < 380 ? 1 : 2),
    };

    final spacing = switch (device) {
      DeviceSize.desktop => 18.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.mobile => 12.0,
      DeviceSize.mobileSmall => 12.0,
    };

    final targetHeight = switch (device) {
      DeviceSize.desktop => 320.0,
      DeviceSize.tablet => 305.0,
      DeviceSize.mobileSmall => 360.0,
      DeviceSize.mobile => (crossAxisCount == 1 ? 360.0 : 315.0),
    };

    return LayoutBuilder(
      builder: (context, c) {
        final totalSpacing = spacing * (crossAxisCount - 1);
        final cardWidth = (c.maxWidth - totalSpacing) / crossAxisCount;
        final childAspectRatio = cardWidth / targetHeight;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: childAspectRatio,
          ),
          itemCount: tickets.length,
          itemBuilder: (_, i) {
            final rawQr = tickets[i].qrCodeSafe;
            final qrData = rawQr.trim();

            // ✅ Tentukan label berdasarkan section
            final type = isCompanionSection ? 'Pendamping' : 'Tiket';

            return _buildQRCard(
              context,
              qrData,
              type,
              ticketIndex: i,
              tickets: tickets,
              isCompanionCard: isCompanionSection,
            );
          },
        );
      },
    );
  }

  Future<XFile?> _qrToPngXFile({
    required String qrData,
    required String fileName,
  }) async {
    final data = qrData.trim();
    if (data.isEmpty) return null;

    final qrPainter = QrPainter(
      data: data,
      version: QrVersions.auto,
      gapless: false,
      color: const Color(0xFF000000),
      emptyColor: const Color(0xFFFFFFFF),
    );

    final picData = await qrPainter.toImageData(320.0);
    if (picData == null) return null;

    final Uint8List bytes = picData.buffer.asUint8List();
    return XFile.fromData(bytes, name: fileName, mimeType: 'image/png');
  }

  Rect? _shareOriginSafe() {
    try {
      final ctx = _scaffoldKey.currentContext;
      if (ctx == null) return null;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null) return null;
      final offset = box.localToGlobal(Offset.zero);
      return offset & box.size;
    } catch (_) {
      return null;
    }
  }

  Future<void> _shareCustomerQRTicketsAsImages(CustomerTransaction tx) async {
    try {
      final origin = _shareOriginSafe();
      final tickets = tx.allTickets;
      if (tickets.isEmpty) return;

      final eventName = tx.eventName;
      final orderId = (tx.orderId ?? tx.id).toString();

      final List<XFile> files = [];
      for (int i = 0; i < tickets.length; i++) {
        final qrData = tickets[i].qrCodeSafe.trim();
        if (qrData.trim().isEmpty) continue;

        final f = await _qrToPngXFile(
          qrData: qrData,
          fileName: '${orderId}_tiket_${i + 1}.png',
        );
        if (f != null) files.add(f);
      }

      if (files.isEmpty) return;
      if (!mounted) return;

      final text =
          '🎫 Tiket Event $eventName\n📋 Order ID: $orderId\n\nSilakan scan QR code untuk masuk ke event.';
      const subject = 'QR Code Tiket Event';

      if (kIsWeb) {
        try {
          await Share.shareXFiles(
            files,
            text: text,
            subject: subject,
            sharePositionOrigin: origin,
          );
          return;
        } catch (_) {
          await Share.share(
            '$text\n\nQR Code tidak bisa dishare sebagai file di browser ini. Silakan screenshot QR di halaman detail.',
            subject: subject,
          );
          return;
        }
      }

      await Share.shareXFiles(
        files,
        text: text,
        subject: subject,
        sharePositionOrigin: origin,
      );
    } catch (_) {}
  }

  Future<void> _shareStaffTicketsAsImages(Transaction tx) async {
    try {
      final origin = _shareOriginSafe();
      final tickets = tx.allTickets;
      final addOns = tx.addOns;

      // Collect all QR data
      final List<Map<String, String>> qrItems = [];

      // Add QR from tickets
      for (int i = 0; i < tickets.length; i++) {
        final qrData = _uuidOnly(tickets[i].qrCodeSafe);
        if (qrData.trim().isNotEmpty) {
          qrItems.add({'qr_data': qrData, 'filename': 'tiket_${i + 1}'});
        }
      }

      // Add QR from add-ons
      if (addOns != null) {
        for (int i = 0; i < addOns.length; i++) {
          final qrData = (addOns[i]['qr_code'] ?? '').toString().trim();
          final name = (addOns[i]['name'] ?? 'addon')
              .toString()
              .toLowerCase()
              .replaceAll(' ', '_');
          if (qrData.isNotEmpty) {
            qrItems.add({'qr_data': qrData, 'filename': '${name}_${i + 1}'});
          }
        }
      }

      if (qrItems.isEmpty) return;

      final eventName = tx.eventName;
      final orderId = (tx.orderId ?? tx.id).toString();

      final List<XFile> files = [];
      for (final item in qrItems) {
        final f = await _qrToPngXFile(
          qrData: item['qr_data']!,
          fileName: '${orderId}_${item['filename']}.png',
        );
        if (f != null) files.add(f);
      }

      if (files.isEmpty) return;
      if (!mounted) return;

      final text =
          '🎫 Tiket Event $eventName\n📋 Order ID: $orderId\n\nSilakan scan QR code untuk masuk ke event.';
      const subject = 'QR Code Tiket Event';

      if (kIsWeb) {
        try {
          await Share.shareXFiles(
            files,
            text: text,
            subject: subject,
            sharePositionOrigin: origin,
          );
          return;
        } catch (_) {
          await Share.share(
            '$text\n\nQR Code tidak bisa dishare sebagai file di browser ini. Silakan screenshot QR di halaman detail.',
            subject: subject,
          );
          return;
        }
      }

      await Share.shareXFiles(
        files,
        text: text,
        subject: subject,
        sharePositionOrigin: origin,
      );
    } catch (_) {}
  }

  // =========================================================
  // SMALL UI
  // =========================================================
  Widget _infoTile(String label, String value, {bool strike = false}) {
    final device = ResponsiveHelper.deviceSize(context);

    final labelSize = switch (device) {
      DeviceSize.desktop => 12.5,
      DeviceSize.tablet => 12.5,
      DeviceSize.mobile => 12.0,
      DeviceSize.mobileSmall => 11.5,
    };

    final valueSize = switch (device) {
      DeviceSize.desktop => 14.5,
      DeviceSize.tablet => 14.0,
      DeviceSize.mobile => 13.5,
      DeviceSize.mobileSmall => 13.0,
    };

    final padV = switch (device) {
      DeviceSize.desktop => 12.0,
      DeviceSize.tablet => 12.0,
      DeviceSize.mobile => 11.0,
      DeviceSize.mobileSmall => 10.0,
    };

    return SizedBox(
      width: double.infinity,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: padV),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14.0),
          border: Border.all(color: Colors.grey.shade200, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              textAlign: TextAlign.left,
              style: GoogleFonts.poppins(
                fontSize: labelSize,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              textAlign: TextAlign.left,
              style: GoogleFonts.poppins(
                fontSize: valueSize,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade900,
                decoration: strike ? TextDecoration.lineThrough : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoTileWidget(String label, Widget widget) {
    final device = ResponsiveHelper.deviceSize(context);

    final labelSize = switch (device) {
      DeviceSize.desktop => 12.5,
      DeviceSize.tablet => 12.5,
      DeviceSize.mobile => 12.0,
      DeviceSize.mobileSmall => 11.5,
    };

    final padV = switch (device) {
      DeviceSize.desktop => 12.0,
      DeviceSize.tablet => 12.0,
      DeviceSize.mobile => 11.0,
      DeviceSize.mobileSmall => 10.0,
    };

    return SizedBox(
      width: double.infinity,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: padV),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14.0),
          border: Border.all(color: Colors.grey.shade200, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              textAlign: TextAlign.left,
              style: GoogleFonts.poppins(
                fontSize: labelSize,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerLeft, child: widget),
          ],
        ),
      ),
    );
  }

  Widget _buildQRCardAll(
    BuildContext context,
    String qrData,
    String name, {
    required String type,
    String status = 'available',
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final isDesktopLike =
        device == DeviceSize.desktop || device == DeviceSize.tablet;

    final bool isUsed = status.toLowerCase().trim() == 'used';

    final titleSize = switch (device) {
      DeviceSize.desktop => 14.0,
      DeviceSize.tablet => 13.5,
      DeviceSize.mobile => 13.0,
      DeviceSize.mobileSmall => 12.5,
    };

    final pad = isDesktopLike ? 14.0 : 12.0;

    final data = qrData.trim();
    final safeData = data.isNotEmpty ? data : 'QR_NOT_AVAILABLE';

    // Different colors for different types
    final cardColor = type == 'addon'
        ? Colors.orange.shade50
        : Colors.purple.shade50;
    final cardBorderColor = type == 'addon'
        ? Colors.orange.shade100
        : Colors.purple.shade100;
    final cardTextColor = type == 'addon'
        ? Colors.orange.shade800
        : Colors.purple.shade800;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isUsed ? Colors.green.shade300 : Colors.grey.shade200,
            width: isUsed ? 1.5 : 1,
          ),
          color: Colors.white,
        ),
        padding: EdgeInsets.all(pad),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: cardBorderColor),
                  ),
                  child: Text(
                    name,
                    style: GoogleFonts.poppins(
                      fontSize: titleSize,
                      fontWeight: FontWeight.w800,
                      color: cardTextColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(child: _buildScanStatusBadge(isUsed)),
                const Spacer(),
                IconButton(
                  tooltip: 'Copy QR',
                  onPressed: data.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(ClipboardData(text: data));
                          if (!mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('✅ QR berhasil disalin'),
                                backgroundColor: Colors.green,
                              ),
                            );
                        },
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: data.isEmpty ? Colors.grey : Colors.grey.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final size = c.maxWidth.clamp(140.0, 190.0);
                        return ColorFiltered(
                          colorFilter: isUsed
                              ? const ColorFilter.matrix(<double>[
                                  0.2126,
                                  0.7152,
                                  0.0722,
                                  0,
                                  0,
                                  0.2126,
                                  0.7152,
                                  0.0722,
                                  0,
                                  0,
                                  0.2126,
                                  0.7152,
                                  0.0722,
                                  0,
                                  0,
                                  0,
                                  0,
                                  0,
                                  1,
                                  0,
                                ])
                              : const ColorFilter.mode(
                                  Colors.transparent,
                                  BlendMode.color,
                                ),
                          child: SizedBox(
                            width: size,
                            height: size,
                            child: QrImageView(
                              data: safeData,
                              version: QrVersions.auto,
                              size: size,
                              gapless: false,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (isUsed)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        color: Colors.green.shade600,
                        size: 48,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isUsed ? Colors.green.shade50 : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isUsed ? Colors.green.shade200 : Colors.grey.shade200,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isUsed ? Icons.check_circle : Icons.qr_code_scanner,
                    size: 14,
                    color: isUsed
                        ? Colors.green.shade700
                        : Colors.grey.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isUsed ? 'Add-on sudah di-scan' : 'Belum di-scan',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isUsed
                          ? Colors.green.shade700
                          : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQRCard(
    BuildContext context,
    String qrData,
    String type, {
    int? ticketIndex,
    List<CustomerTicket>? tickets,
    bool isCompanionCard = false,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final isDesktopLike =
        device == DeviceSize.desktop || device == DeviceSize.tablet;

    final titleSize = switch (device) {
      DeviceSize.desktop => 14.0,
      DeviceSize.tablet => 13.5,
      DeviceSize.mobile => 13.0,
      DeviceSize.mobileSmall => 12.5,
    };

    final pad = isDesktopLike ? 14.0 : 12.0;

    final data = qrData.trim();
    final safeData = data.isNotEmpty ? data : 'QR_NOT_AVAILABLE';

    // Status scan dari ticket
    final bool isUsed =
        ticketIndex != null &&
        tickets != null &&
        ticketIndex < tickets.length &&
        tickets[ticketIndex].statusSafe.toLowerCase().trim() == 'used';

    // Warna berbeda untuk companion card
    final cardColor = isCompanionCard
        ? Colors.orange.shade50
        : Colors.purple.shade50;
    final cardBorderColor = isCompanionCard
        ? Colors.orange.shade100
        : Colors.purple.shade100;
    final cardTextColor = isCompanionCard
        ? Colors.orange.shade800
        : Colors.purple.shade800;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            // border merah tipis kalau sudah di-scan (visual cepat)
            color: isUsed ? Colors.green.shade300 : Colors.grey.shade200,
            width: isUsed ? 1.5 : 1,
          ),
          color: Colors.white,
        ),
        padding: EdgeInsets.all(pad),
        child: Column(
          children: [
            // ── Header: label tipe + status scan + copy ──
            Row(
              children: [
                // Label tipe (Tiket / Pendamping) — tidak shrink
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: cardBorderColor),
                  ),
                  child: Text(
                    type,
                    style: GoogleFonts.poppins(
                      fontSize: titleSize,
                      fontWeight: FontWeight.w800,
                      color: cardTextColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(child: _buildScanStatusBadge(isUsed)),
                const Spacer(),

                // Copy button — fixed di kanan
                IconButton(
                  tooltip: 'Copy QR',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: data.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(ClipboardData(text: data));
                          if (!mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('✅ QR berhasil disalin'),
                                backgroundColor: Colors.green,
                              ),
                            );
                        },
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: data.isEmpty ? Colors.grey : Colors.grey.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // ── QR Image (greyed-out overlay kalau sudah di-scan) ──
            // Ganti Expanded section:
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final size = c.maxWidth.clamp(140.0, 190.0);
                        return ColorFiltered(
                          colorFilter: isUsed
                              ? const ColorFilter.matrix(<double>[
                                  0.2126,
                                  0.7152,
                                  0.0722,
                                  0,
                                  0,
                                  0.2126,
                                  0.7152,
                                  0.0722,
                                  0,
                                  0,
                                  0.2126,
                                  0.7152,
                                  0.0722,
                                  0,
                                  0,
                                  0,
                                  0,
                                  0,
                                  1,
                                  0,
                                ])
                              : const ColorFilter.mode(
                                  Colors.transparent,
                                  BlendMode.color,
                                ),
                          child: SizedBox(
                            width: size,
                            height: size,
                            child: QrImageView(
                              data: safeData,
                              version: QrVersions.auto,
                              size: size,
                              gapless: false,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (isUsed)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        color: Colors.green.shade600,
                        size: 48,
                      ),
                    ),
                ],
              ),
            ),

            // ── Footer: teks keterangan status ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isUsed ? Colors.green.shade50 : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isUsed ? Colors.green.shade200 : Colors.grey.shade200,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isUsed ? Icons.check_circle : Icons.qr_code_scanner,
                    size: 14,
                    color: isUsed
                        ? Colors.green.shade700
                        : Colors.grey.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isUsed ? 'Tiket sudah di-scan' : 'Belum di-scan',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isUsed
                          ? Colors.green.shade700
                          : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentStatusBadge(String status) {
    final s = status.toLowerCase().trim();

    Color backgroundColor;
    Color textColor;
    IconData icon;
    String displayText;

    if (_isPaid(s)) {
      backgroundColor = const Color(0xFFE8F5E8);
      textColor = const Color(0xFF2E7D32);
      icon = Icons.check_circle;
      displayText = 'Lunas';
    } else if (_isPending(s)) {
      backgroundColor = const Color(0xFFFFF3E0);
      textColor = const Color(0xFFEF6C00);
      icon = Icons.schedule;
      displayText = 'Pending';
    } else if (_isFailed(s)) {
      backgroundColor = const Color(0xFFFFEBEE);
      textColor = const Color(0xFFC62828);
      icon = Icons.error;
      displayText = 'Gagal';
    } else {
      backgroundColor = const Color(0xFFF5F5F5);
      textColor = const Color(0xFF616161);
      icon = Icons.help_outline;
      displayText = status.trim().isNotEmpty ? status : 'Tidak Diketahui';
    }

    final device = ResponsiveHelper.deviceSize(context);
    final fontSize = switch (device) {
      DeviceSize.desktop => 12.0,
      DeviceSize.tablet => 12.0,
      DeviceSize.mobile => 11.5,
      DeviceSize.mobileSmall => 11.0,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: textColor.withOpacity(0.28), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Text(
              displayText,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Badge kecil status scan — hijau "Sudah Scan" / abu "Belum Scan"
  Widget _buildScanStatusBadge(bool isUsed) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isUsed ? Colors.green.shade100 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isUsed ? Colors.green.shade300 : Colors.grey.shade300,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUsed ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 12,
            color: isUsed ? Colors.green.shade700 : Colors.grey.shade500,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              isUsed ? 'Sudah Scan' : 'Belum Scan',
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: isUsed ? Colors.green.shade700 : Colors.grey.shade500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
