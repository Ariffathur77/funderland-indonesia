import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/booking/booking_bloc.dart';

import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';

import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';

class BookingForm extends StatefulWidget {
  final EventManagement event;

  /// Payment method: "TUNAI", "NON-TUNAI", or "MIDTRANS"
  /// - TUNAI/NON-TUNAI: staff flow (PAID, redirect_url null)
  /// - MIDTRANS: customer flow (PENDING, redirect_url)
  final String paymentMethod;

  const BookingForm({
    super.key,
    required this.event,
    required this.paymentMethod,
  });

  @override
  State<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<BookingForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneController;

  String? _customerName;

  // Backend kamu yang kirim WhatsApp otomatis.
  // Flutter jangan pernah buka WA link, biar tidak redirect.
  bool _isPrinting = false; // hanya kalau manual print kamu aktifkan

  int _ticketQuantity = 1;
  int _companionQuantity = 0;
  late DateTime _selectedDate;

  int _totalPrice = 0;
  bool _payTriggered = false;

  bool _isCustomerLogin = false;
  bool _isStaffLogin = false;

  String? _pendingOrderId;

  // ✅ Add-ons (untuk TUNAI & NON-TUNAI)
  List<dynamic> _addOns = [];
  final Map<int, int> _addonQty = {};
  bool _loadingAddOns = false;

  // ✅ Anti double print (kalau suatu saat kamu aktifkan manual print)
  String? _printedOrderId;

  // ✅ Anti double handle success
  String? _handledSuccessOrderId;

  // =========================
  // HELPERS
  // =========================

  String _getOrderId(dynamic booking) {
    try {
      final dyn = booking as dynamic;
      final v = dyn.orderId ?? dyn.order_id;
      if (v == null) return '';
      return v.toString();
    } catch (_) {
      return '';
    }
  }

  int _clampInt(int v, {required int min, int? max}) {
    if (v < min) return min;
    if (max != null && v > max) return max;
    return v;
  }

  int _parseQty(String s, {required int fallback}) {
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return fallback;
    return int.tryParse(digits) ?? fallback;
  }

  // ============================================================
  // ✅ Print via PrintNode (BATCH - all tickets in 1 request)
  // ============================================================
  Future<void> _printWithPrintNodeDirect({
    required List<String> qrCodes,
    required String eventName,
    required String customerName,
    required DateTime bookingDate,
  }) async {
    if (qrCodes.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ Tidak ada QR code untuk dicetak'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isPrinting = true);

    try {
      // Call PrintNode API to get agent info (auto-detect by IP)
      final agentResponse = await http
          .get(
            Uri.parse('https://print.itmsmartsafety.biz.id/api/agent/me'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 30));

      if (agentResponse.statusCode != 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '❌ Printer agent tidak terdeteksi. Pastikan driver sudah terinstall.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final agentData = jsonDecode(agentResponse.body);
      final agentName = agentData['name'] ?? '';
      final defaultPrinter = agentData['default_printer'] as String?;
      final isOnline = agentData['online'] == true;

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
            content: Text(
              '❌ Printer agent offline. Pastikan komputer menyala.',
            ),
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
              '❌ Printer belum terhubung. Pastikan printer dalam keadaan menyala.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // ✅ BATCH PRINTING: Build items array with all QR codes
      final List<Map<String, dynamic>> items = [];
      for (final qrCode in qrCodes) {
        final cleanQrCode = qrCode.replaceAll('(', '').replaceAll(')', '');
        items.add({'qr_code': '($cleanQrCode)'});
      }

      // Format order time
      final orderTime = DateFormat('yyyy-MM-dd HH:mm').format(bookingDate);

      // ✅ Send BATCH request (1 request for all tickets)
      final response = await http
          .post(
            Uri.parse('https://print.itmsmartsafety.biz.id/api/jobs/multi'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'X-API-Key':
                  'pbapi_620b90ea8d01b40d4275a093b87d08f7d8f23a240a6e9607fb4236d0',
            },
            body: jsonEncode({
              'paper': 'thermal_80mm',
              'event_name': eventName,
              'order_time': orderTime,
              'items': items,
              'copies': 1,
              'options': {
                'page_break_between_items': true,
                'continuous_print': false,
              },
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Print ${qrCodes.length} QR dikirim ke $defaultPrinter',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Gagal print QR: ${response.statusCode}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  // ============================================================
  // Wrapper method to print booking using PrintNode (auto-detect)
  // Ambil QR codes dari transaction details, lalu print
  // ============================================================
  Future<void> _printBookingWithPrintNode(dynamic booking) async {
    if (!mounted) return;
    if (_isPrinting) return;

    final String orderId = _getOrderId(booking);
    if (orderId.isEmpty) return;

    // Show loading indicator
    setState(() => _isPrinting = true);

    try {
      // Get transaction details to fetch QR codes
      final repo = RepositoryProvider.of<BookingRepository>(context);
      final tx = await repo.getTransactionByOrderId(orderId);

      // Get all QR codes from tickets
      final List<String> qrCodes = [];
      for (final detail in tx.details) {
        for (final ticket in detail.tickets) {
          final qrCode = ticket.qrCodeSafe.trim();
          if (qrCode.isNotEmpty) {
            qrCodes.add(qrCode);
          }
        }
      }

      if (qrCodes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ QR code tidak ditemukan untuk booking ini'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Print all QR codes
      await _printWithPrintNodeDirect(
        qrCodes: qrCodes,
        eventName: widget.event.name,
        customerName: _customerName ?? '',
        bookingDate: _selectedDate,
      );
    } catch (e) {
      if (!mounted) return;
      debugPrint('Error getting QR codes: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Gagal mengambil QR code: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  int _asInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  String _normalizePaymentMethod(String v) {
    return v
        .trim()
        .toUpperCase()
        .replaceAll('_', '-')
        .replaceAll(RegExp(r'\s+'), '-');
  }

  /// ✅ effective payment method:
  /// - staff: MIDTRANS tidak dipakai -> dipaksa jadi NON-TUNAI
  /// - customer: MIDTRANS hanya kalau memang MIDTRANS
  String get _effectivePaymentMethod {
    final m = _normalizePaymentMethod(widget.paymentMethod);

    if (_isStaffLogin) {
      if (m == 'TUNAI') return 'TUNAI';
      return 'NON-TUNAI';
    }

    if (m == 'MIDTRANS') return 'MIDTRANS';
    if (m == 'TUNAI') return 'TUNAI';
    return 'NON-TUNAI';
  }

  bool get _isTunaiOrNonTunai =>
      _effectivePaymentMethod == 'TUNAI' ||
      _effectivePaymentMethod == 'NON-TUNAI';

  bool get _isMidtransPayment =>
      _effectivePaymentMethod == 'MIDTRANS' && _isCustomerLogin;

  /// ✅ Auto print - now works for all users with Tunai/Non-Tunai payment
  bool get _shouldAutoPrintNow => _isTunaiOrNonTunai;

  /// ✅ Auto open WA - AKTIFKAN untuk Kirim WhatsApp setelah booking sukses
  // bool get _shouldAutoOpenWhatsApp => true;

  /// Normalisasi nomor HP ke format 62xxx
  String _normalizePhoneTo62(String raw) {
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.isEmpty) return '';
    if (d.startsWith('0')) d = '62${d.substring(1)}';
    if (d.startsWith('8')) d = '62$d';
    return d;
  }

  /// Buka WhatsApp dengan pesan teks
  Future<void> _openWhatsAppWithText({
    required String phoneRaw,
    required String message,
  }) async {
    final phone = _normalizePhoneTo62(phoneRaw);
    if (phone.isEmpty) return;

    // Coba WhatsApp app dulu
    final waAppUri = Uri.parse(
      'whatsapp://send?phone=$phone&text=${Uri.encodeComponent(message)}',
    );

    final canOpenApp = await canLaunchUrl(waAppUri);
    if (canOpenApp) {
      final ok = await launchUrl(
        waAppUri,
        mode: LaunchMode.externalApplication,
      );
      if (ok) return;
    }

    // Fallback ke WhatsApp Web
    final waWebUri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );

    final okWeb = await launchUrl(
      waWebUri,
      mode: LaunchMode.externalApplication,
    );
    if (!okWeb) throw Exception('Gagal buka WhatsApp');
  }

  @override
  void initState() {
    super.initState();

    String initialPhone = '';

    // detect customer login
    try {
      final st = context.read<CustomerAuthBloc>().state;
      if (st is CustomerAuthAuthenticated) {
        _isCustomerLogin = true;
        initialPhone = st.user.phone;
        _customerName = st.user.name;
      }
    } catch (_) {}

    // detect staff/admin login
    try {
      final st = context.read<AuthBloc>().state;
      if (st is AuthAuthenticated) {
        _isStaffLogin = true;
      }
    } catch (_) {}

    _phoneController = TextEditingController(text: initialPhone);

    // tanggal default (clamp ke range event)
    final now = DateTime.now();
    if (now.isBefore(widget.event.startDate)) {
      _selectedDate = widget.event.startDate;
    } else if (now.isAfter(widget.event.endDate)) {
      _selectedDate = widget.event.endDate;
    } else {
      _selectedDate = now;
    }

    // Guard cashEnabled hanya untuk TUNAI (NON-TUNAI tetap boleh)
    if (_effectivePaymentMethod == 'TUNAI' &&
        widget.event.cashEnabled != true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Event ini tidak mengizinkan pembayaran tunai.'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.of(context, rootNavigator: true).pop();
      });
      return;
    }

    // TUNAI/NON-TUNAI: load add-ons
    if (_isTunaiOrNonTunai) {
      _loadAddOns();

      // staff: default phone kosong (opsional)
      if (!_isCustomerLogin) {
        _phoneController.text = '';
      }
    }

    _recalculateTotal();

    // info kalau staff dapat MIDTRANS dari parent
    if (_isStaffLogin &&
        _normalizePaymentMethod(widget.paymentMethod) == 'MIDTRANS') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ℹ️ Mode staff: Midtrans nonaktif. Dipakai NON-TUNAI.',
            ),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  // ENTER = submit (tidak dobel saat loading)
  void _submitByEnter() {
    if (!mounted) return;
    if (_isPrinting) return;

    final st = context.read<BookingBloc>().state;
    final isLoading = st is BookingLoading || st is BookingPayLoading;
    if (isLoading) return;

    _submitBooking();
  }

  // =========================
  // ADD-ONS
  // =========================
  Future<void> _loadAddOns() async {
    setState(() {
      _loadingAddOns = true;
      _addOns = [];
      _addonQty.clear();
    });

    try {
      final repo = RepositoryProvider.of<BookingRepository>(context);
      final list = await repo.getEventAddOns(widget.event.id);

      if (!mounted) return;

      setState(() {
        _addOns = list;
        for (final a in list) {
          final id = _asInt((a as dynamic).id);
          _addonQty[id] = _addonQty[id] ?? 0;
        }
        _loadingAddOns = false;
      });

      _recalculateTotal();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingAddOns = false);
    }
  }

  int _calcAddOnTotal() {
    int total = 0;
    for (final a in _addOns) {
      final id = _asInt((a as dynamic).id);
      final qty = _addonQty[id] ?? 0;
      if (qty <= 0) continue;

      final eff = _asInt((a as dynamic).effectivePrice);
      final normal = _asInt((a as dynamic).price);

      final unitPrice = (eff > 0) ? eff : normal;
      total += qty * unitPrice;
    }
    return total;
  }

  List<Map<String, dynamic>> _getAddOnSelections() {
    final out = <Map<String, dynamic>>[];
    _addonQty.forEach((id, qty) {
      if (qty > 0) out.add({'add_on_id': id, 'qty': qty});
    });
    return out;
  }

  // =========================
  // PRICE LOGIC
  // =========================
  bool _isWeekend(DateTime dt) =>
      dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;

  bool _promoActive(EventManagement e, DateTime date) {
    if (!e.promoEnabled) return false;
    if (e.promoStartDate == null || e.promoEndDate == null) return false;
    return !date.isBefore(e.promoStartDate!) && !date.isAfter(e.promoEndDate!);
  }

  int _regularBasePrice(EventManagement e, DateTime date) {
    final isWeekend = _isWeekend(date);
    final dayType = isWeekend ? 'weekend' : 'weekday';

    if (e.saleEvents.isNotEmpty) {
      for (final se in e.saleEvents) {
        final t = se.ticketType.toUpperCase();
        final d = se.dayType.toLowerCase();
        if (t.contains('REGULAR') && d.contains(dayType) && se.price > 0) {
          return se.price;
        }
      }
    }

    final weekday = e.ticketPrice ?? 0;
    final weekend = e.weekendPrice ?? 0;
    return isWeekend
        ? (weekend > 0 ? weekend : weekday)
        : (weekday > 0 ? weekday : weekend);
  }

  int _regularPrice(DateTime date) {
    final e = widget.event;
    final base = _regularBasePrice(e, date);

    if (_promoActive(e, date)) {
      final pNormal = e.promoPrice ?? 0;
      final pWeekend = e.promoWeekendPrice ?? 0;
      final promoFinal = _isWeekend(date)
          ? (pWeekend > 0 ? pWeekend : pNormal)
          : pNormal;
      if (promoFinal > 0) return promoFinal;
    }
    return base;
  }

  int _companionPrice(DateTime date) {
    final e = widget.event;

    if (e.freeCompanion == true) return 0;

    final isW = _isWeekend(date);
    final weekday = e.companionTicketPrice ?? 0;
    final weekend = e.companionWeekendPrice ?? 0;

    return isW
        ? (weekend > 0 ? weekend : weekday)
        : (weekday > 0 ? weekday : weekend);
  }

  int _calcTotalPrice(DateTime date, int ticketQty, int companionQty) {
    final ticketPrice = _regularPrice(date);
    final companionPrice = _companionPrice(date);
    final addOnTotal = _calcAddOnTotal();

    return (ticketQty * ticketPrice) +
        (companionQty * companionPrice) +
        addOnTotal;
  }

  void _recalculateTotal() {
    if (!mounted) return;
    setState(() {
      _totalPrice = _calcTotalPrice(
        _selectedDate,
        _ticketQuantity,
        _companionQuantity,
      );
    });
  }

  // =========================
  // SUBMIT
  // =========================
  Future<void> _submitTunaiOrNonTunai() async {
    if (!mounted) return;
    FocusScope.of(context).unfocus();

    if (_formKey.currentState?.validate() != true) return;

    if (_selectedDate.isBefore(widget.event.startDate) ||
        _selectedDate.isAfter(widget.event.endDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ Tanggal booking tidak valid"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final phone = _phoneController.text.trim();

    final bookingData = BookingData(
      eventId: widget.event.id,
      bookingDate: _selectedDate,
      phoneNumber: phone,
      customerName: (_customerName ?? '').trim().isEmpty ? null : _customerName,
      ticketQuantity: _ticketQuantity,
      companionQuantity: _companionQuantity,
      paymentMethod: _effectivePaymentMethod,
      addOns: _getAddOnSelections(),
      // ✅ ini yang bikin backend kirim WA otomatis
      sendWhatsapp: phone.isNotEmpty,
    );

    _payTriggered = false;
    context.read<BookingBloc>().add(SubmitBooking(bookingData));
  }

  Future<void> _submitBooking() async {
    if (!mounted) return;
    FocusScope.of(context).unfocus();

    if (_formKey.currentState?.validate() != true) return;

    if (_selectedDate.isBefore(widget.event.startDate) ||
        _selectedDate.isAfter(widget.event.endDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ Tanggal booking tidak valid"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_isTunaiOrNonTunai) {
      await _submitTunaiOrNonTunai();
      return;
    }

    if (_isMidtransPayment) {
      final bookingData = BookingData(
        eventId: widget.event.id,
        bookingDate: _selectedDate,
        phoneNumber: _phoneController.text.trim(),
        customerName: (_customerName ?? '').trim().isNotEmpty
            ? _customerName
            : null,
        ticketQuantity: _ticketQuantity,
        companionQuantity: _companionQuantity,
        paymentMethod: 'MIDTRANS',
        cashierName: 'Biantika',
        sendWhatsapp: true, // ✅ backend kirim WA customer
      );

      _payTriggered = false;
      context.read<BookingBloc>().add(SubmitBooking(bookingData));
      return;
    }

    await _submitTunaiOrNonTunai();
  }

  Future<void> _pickDate() async {
    final firstDate = DateTime(
      widget.event.startDate.year,
      widget.event.startDate.month,
      widget.event.startDate.day,
    );
    final lastDate = DateTime(
      widget.event.endDate.year,
      widget.event.endDate.month,
      widget.event.endDate.day,
    );

    DateTime initial = _selectedDate;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (!mounted) return;

    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      _recalculateTotal();
    }
  }

  /// ✅ ONLY for Midtrans. Block WA URL 100% to prevent redirect.
  Future<bool> _openExternal(String url) async {
    try {
      final u = url.trim().toLowerCase();

      // 🚫 hard block WA so it never redirects again
      if (u.startsWith('whatsapp:') ||
          u.contains('wa.me') ||
          u.contains('api.whatsapp.com')) {
        debugPrint('Blocked WhatsApp redirect URL: $url');
        return false;
      }

      final uri = Uri.parse(url);
      final can = await canLaunchUrl(uri);
      if (!can) return false;

      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  bool _looksLikeUnregisteredCustomerError(String msg) {
    final m = msg.toLowerCase();
    if (m.contains('belum terdaftar') ||
        m.contains('register terlebih dahulu') ||
        m.contains('silakan register')) {
      return true;
    }
    if (m.contains('tidak ditemukan di sistem') ||
        (m.contains('nomor whatsapp') && m.contains('tidak ditemukan'))) {
      return true;
    }
    return false;
  }

  String? _validatePhone(String? v) {
    if (_isTunaiOrNonTunai && !_isCustomerLogin) return null;

    if (_isMidtransPayment) {
      final raw = (v ?? '').trim();
      if (raw.isEmpty) return 'No. HP wajib diisi';

      final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length < 9) return 'No. HP terlalu pendek';

      final ok =
          digits.startsWith('08') ||
          digits.startsWith('8') ||
          digits.startsWith('62');
      if (!ok) return 'Format No. HP tidak valid (contoh: 08xxxx / 628xxxx)';
    }

    return null;
  }

  void _showUnregisteredDialog(String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nomor belum terdaftar'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context, rootNavigator: true).pushNamed(
                '/customer-register',
                arguments: {'prefill_phone': _phoneController.text.trim()},
              );
            },
            child: const Text('Daftar'),
          ),
        ],
      ),
    );
  }

  String _getTicketPriceDisplay() {
    final price = _regularPrice(_selectedDate);
    final dayType = _isWeekend(_selectedDate) ? "weekend" : "weekday";
    return "${_formatCurrency(price)} ($dayType)";
  }

  String _getCompanionPriceDisplay() {
    if (widget.event.freeCompanion == true) return "Gratis";
    final price = _companionPrice(_selectedDate);
    final dayType = _isWeekend(_selectedDate) ? "weekend" : "weekday";
    return "${_formatCurrency(price)} ($dayType)";
  }

  String _formatCurrency(int amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  // =========================
  // UI
  // =========================
  Widget _buildPhoneFieldForStaff(
    BuildContext context, {
    required double bodyFontSize,
    required DeviceSize device,
  }) {
    return TextFormField(
      controller: _phoneController,
      decoration: InputDecoration(
        labelText: "No. Telepon (Opsional)",
        hintText: "Contoh: 08xxxx / 628xxxx (boleh kosong)",
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.phone),
        filled: true,
        fillColor: Colors.grey.shade100,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: (device == DeviceSize.mobileSmall) ? 10 : 14,
        ),
      ),
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.next,
      validator: _validatePhone,
      onFieldSubmitted: (_) => _submitByEnter(),
      style: TextStyle(fontSize: bodyFontSize + 1),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final double maxWidth = switch (device) {
      DeviceSize.mobileSmall => 360,
      DeviceSize.mobile => 420,
      DeviceSize.tablet => 520,
      DeviceSize.desktop => 560,
    };

    final EdgeInsets dialogInset = switch (device) {
      DeviceSize.mobileSmall => const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 20,
      ),
      DeviceSize.mobile => const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 24,
      ),
      DeviceSize.tablet => const EdgeInsets.symmetric(
        horizontal: 28,
        vertical: 28,
      ),
      DeviceSize.desktop => const EdgeInsets.symmetric(
        horizontal: 32,
        vertical: 32,
      ),
    };

    final double radius = (sizes.radius + 4).clamp(12, 22).toDouble();

    final double headerPad = switch (device) {
      DeviceSize.mobileSmall => 12,
      DeviceSize.mobile => 16,
      DeviceSize.tablet => 18,
      DeviceSize.desktop => 20,
    };

    final double bodyPad = switch (device) {
      DeviceSize.mobileSmall => 12,
      DeviceSize.mobile => 16,
      DeviceSize.tablet => 18,
      DeviceSize.desktop => 20,
    };

    final double fieldGap = switch (device) {
      DeviceSize.mobileSmall => 10,
      DeviceSize.mobile => 14,
      DeviceSize.tablet => 16,
      DeviceSize.desktop => 16,
    };

    final double titleFontSize = switch (device) {
      DeviceSize.mobileSmall => sizes.h3 - 4,
      DeviceSize.mobile => sizes.h3,
      DeviceSize.tablet => sizes.h3 + 2,
      DeviceSize.desktop => sizes.h3 + 4,
    };

    final double bodyFontSize = switch (device) {
      DeviceSize.mobileSmall => sizes.body - 1,
      DeviceSize.mobile => sizes.body,
      DeviceSize.tablet => sizes.body + 1,
      DeviceSize.desktop => sizes.body + 2,
    };

    final double buttonFontSize = switch (device) {
      DeviceSize.mobileSmall => sizes.buttonFontSize - 1,
      DeviceSize.mobile => sizes.buttonFontSize,
      DeviceSize.tablet => sizes.buttonFontSize + 1,
      DeviceSize.desktop => sizes.buttonFontSize + 2,
    };

    final priceFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final methodLabel = _effectivePaymentMethod;

    return BlocListener<BookingBloc, BookingState>(
      listener: (context, state) async {
        if (!mounted) return;

        if (state is BookingFailure) {
          final msg = state.message;

          if (_isMidtransPayment && _looksLikeUnregisteredCustomerError(msg)) {
            _showUnregisteredDialog(msg);
            return;
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("❌ $msg"), backgroundColor: Colors.red),
          );
          return;
        }

        Future<void> handleStaffSuccess(dynamic booking) async {
          final String orderId = _getOrderId(booking);

          if (orderId.isNotEmpty && _handledSuccessOrderId == orderId) return;
          if (orderId.isNotEmpty) _handledSuccessOrderId = orderId;

          _pendingOrderId = orderId.isNotEmpty ? orderId : null;

          if (_shouldAutoPrintNow) {
            // Use new PrintNode direct print method
            await _printBookingWithPrintNode(booking);
          }

          // ✅ WhatsApp sudah dikirim otomatis oleh backend via sendWhatsapp: true/false
          // Tidak perlu pemanggilan manual lagi (mencegah double sending)

          // ✅ BUKA WHATSAPP OTOMATIS DENGAN QR CODE (langsung, tanpa redirect)
          // if (_shouldAutoOpenWhatsApp) {
          //   final phoneRaw = _phoneController.text.trim();
          //   if (phoneRaw.isNotEmpty) {
          //     // Ambil QR code dari transaction
          //     String qrInfo = '';
          //     try {
          //       if (orderId.isNotEmpty) {
          //         final repo = RepositoryProvider.of<BookingRepository>(
          //           context,
          //         );
          //         final tx = await repo.getTransactionByOrderId(orderId);
          //         if (tx.details.isNotEmpty) {
          //           final detail = tx.details.first;
          //           if (detail.tickets.isNotEmpty) {
          //             final qrCode = detail.tickets.first.qrCodeSafe;
          //             if (qrCode.isNotEmpty) {
          //               qrInfo = '\n\n🎫 QR Code:\n$qrCode';
          //             }
          //           }
          //         }
          //       }
          //     } catch (e) {
          //       debugPrint('Gagal ambil QR: $e');
          //     }

          //     final msg =
          //         'Terima kasih telah booking! 🎟️\n\n'
          //         '📋 Order ID: ${orderId.isNotEmpty ? orderId : '-'}'
          //         '$qrInfo\n\n'
          //         'Jika ada pertanyaan, hubungi kasir.';

          //     WidgetsBinding.instance.addPostFrameCallback((_) async {
          //       try {
          //         await _openWhatsAppWithText(phoneRaw: phoneRaw, message: msg);
          //       } catch (e) {
          //         debugPrint('Gagal buka WhatsApp: $e');
          //       }
          //     });
          //   }
          // }

          if (!mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("✅ Transaksi berhasil dibuat"),
              backgroundColor: Colors.green,
            ),
          );

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            Navigator.of(context, rootNavigator: true).pop();

            context.read<SalesHistoryBloc>().add(
              const ClearSalesHistoryCache(),
            );
            context.read<SalesHistoryBloc>().add(
              LoadSalesHistory(
                mode: SalesHistoryMode.paid,
                page: 1,
                pageSize: 20,
                forceRefresh: true,
              ),
            );
          });
        }

        if (state is BookingCashSuccess) {
          await handleStaffSuccess(state.booking);
          return;
        }

        if (state is BookingSuccess) {
          final orderId = state.booking.orderId;
          final redirectUrl = state.booking.redirectUrl;

          // STAFF (TUNAI/NON-TUNAI)
          if (_isTunaiOrNonTunai) {
            await handleStaffSuccess(state.booking);
            return;
          }

          // CUSTOMER MIDTRANS
          if (_isMidtransPayment) {
            _pendingOrderId = orderId;

            if ((redirectUrl == null || redirectUrl.isEmpty) &&
                !_payTriggered) {
              _payTriggered = true;
              context.read<BookingBloc>().add(PayBooking(orderId));
              return;
            }

            if (redirectUrl != null && redirectUrl.isNotEmpty) {
              final ok = await _openExternal(redirectUrl);
              if (ok && mounted) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  Navigator.of(context, rootNavigator: true).pop();

                  // ✅ Untuk customer: refresh riwayat penjualan setelah pembayaran
                  if (_isCustomerLogin && _pendingOrderId != null) {
                    // Refresh customer sales history
                    context.read<CustomerSalesHistoryBloc>().add(
                      const LoadCustomerSalesHistory(searchQuery: null),
                    );

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          '✅ Pembayaran selesai. Silakan check WhatsApp untuk QR Tiket.',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                });
              }
            }
          }
        }

        if (state is BookingPaySuccess) {
          if (!_isMidtransPayment) return;

          final url = state.redirectUrl;
          final ok = await _openExternal(url);

          if (!ok) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text("❌ Gagal buka browser: $url"),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }

          if (!mounted) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            Navigator.of(context, rootNavigator: true).pop();

            // ✅ Untuk customer: refresh riwayat penjualan setelah pembayaran
            if (_isCustomerLogin && _pendingOrderId != null) {
              context.read<CustomerSalesHistoryBloc>().add(
                const LoadCustomerSalesHistory(searchQuery: null),
              );

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    '✅ Pembayaran selesai. Silakan check WhatsApp untuk QR Tiket.',
                  ),
                  backgroundColor: Colors.green,
                ),
              );
            }
          });
        }
      },
      child: Shortcuts(
        shortcuts: <LogicalKeySet, Intent>{
          LogicalKeySet(LogicalKeyboardKey.enter): const ActivateIntent(),
          LogicalKeySet(LogicalKeyboardKey.numpadEnter): const ActivateIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (intent) {
                _submitByEnter();
                return null;
              },
            ),
          },
          child: Focus(
            autofocus: true,
            child: Dialog(
              insetPadding: dialogInset,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: SingleChildScrollView(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // HEADER
                          Container(
                            padding: EdgeInsets.all(headerPad),
                            color: Theme.of(
                              context,
                            ).primaryColor.withOpacity(0.10),
                            child: Column(
                              children: [
                                Text(
                                  widget.event.name,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        fontSize: titleFontSize,
                                      ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withOpacity(0.20),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    methodLabel,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // BODY
                          Padding(
                            padding: EdgeInsets.all(bodyPad),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildInfoRow(
                                  context,
                                  label: "Harga Tiket",
                                  value: _getTicketPriceDisplay(),
                                  sizes: sizes,
                                ),
                                _buildInfoRow(
                                  context,
                                  label: "Harga Pendamping",
                                  value: _getCompanionPriceDisplay(),
                                  sizes: sizes,
                                ),
                                const Divider(height: 24),
                                _buildInfoRow(
                                  context,
                                  label: "Total Harga",
                                  value: priceFormatter.format(_totalPrice),
                                  sizes: sizes,
                                  isTotal: true,
                                ),
                                SizedBox(height: fieldGap),

                                if (_isTunaiOrNonTunai) ...[
                                  _buildPhoneFieldForStaff(
                                    context,
                                    bodyFontSize: bodyFontSize,
                                    device: device,
                                  ),
                                  const SizedBox(height: 4),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 4,
                                      left: 12,
                                    ),
                                    child: Text(
                                      'Opsional. Tidak wajib terdaftar sebagai customer.',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: fieldGap),
                                ],

                                if (_isMidtransPayment) ...[
                                  TextFormField(
                                    controller: _phoneController,
                                    decoration: InputDecoration(
                                      labelText: "No. HP",
                                      border: const OutlineInputBorder(),
                                      prefixIcon: const Icon(Icons.phone),
                                      filled: true,
                                      fillColor: Colors.grey.shade100,
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical:
                                            (device == DeviceSize.mobileSmall)
                                            ? 10
                                            : 14,
                                      ),
                                    ),
                                    keyboardType: TextInputType.phone,
                                    readOnly: true,
                                    style: TextStyle(
                                      fontSize: bodyFontSize + 1,
                                    ),
                                    validator: _validatePhone,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submitByEnter(),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 4,
                                      left: 12,
                                    ),
                                    child: Text(
                                      'Pembayaran online (Midtrans) khusus customer',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: fieldGap),
                                ],

                                _buildCounterField(
                                  context,
                                  label: "Jumlah Tiket",
                                  value: _ticketQuantity,
                                  min: 1,
                                  sizes: sizes,
                                  onChanged: (v) {
                                    setState(() => _ticketQuantity = v);
                                    _recalculateTotal();
                                  },
                                ),
                                SizedBox(height: fieldGap),

                                _buildCounterField(
                                  context,
                                  label: "Jumlah Pendamping",
                                  value: _companionQuantity,
                                  min: 0,
                                  sizes: sizes,
                                  onChanged: (v) {
                                    setState(() => _companionQuantity = v);
                                    _recalculateTotal();
                                  },
                                ),

                                if (_isTunaiOrNonTunai) ...[
                                  SizedBox(height: fieldGap),
                                  _buildAddOnsSection(
                                    context,
                                    sizes,
                                    priceFormatter,
                                  ),
                                ],

                                SizedBox(height: fieldGap),
                                _buildDatePickerField(context, sizes),
                              ],
                            ),
                          ),

                          // FOOTER
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              bodyPad,
                              0,
                              bodyPad,
                              bodyPad,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextButton(
                                    onPressed: () => Navigator.of(
                                      context,
                                      rootNavigator: true,
                                    ).pop(),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.symmetric(
                                        vertical:
                                            (device == DeviceSize.mobileSmall)
                                            ? 10
                                            : 12,
                                      ),
                                    ),
                                    child: Text(
                                      "Batal",
                                      style: TextStyle(
                                        fontSize: buttonFontSize,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 2,
                                  child: BlocBuilder<BookingBloc, BookingState>(
                                    builder: (context, state) {
                                      final isLoading =
                                          (state is BookingLoading ||
                                              state is BookingPayLoading) ||
                                          _isPrinting;

                                      return ElevatedButton(
                                        onPressed: isLoading
                                            ? null
                                            : _submitBooking,
                                        style: ElevatedButton.styleFrom(
                                          padding: EdgeInsets.symmetric(
                                            vertical:
                                                (device ==
                                                    DeviceSize.mobileSmall)
                                                ? 12
                                                : 14,
                                          ),
                                          backgroundColor:
                                              Colors.orange.shade700,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              sizes.radius,
                                            ),
                                          ),
                                        ),
                                        child: isLoading
                                            ? Shimmer.fromColors(
                                                baseColor: Colors.white
                                                    .withOpacity(0.8),
                                                highlightColor: Colors.white,
                                                child: Text(
                                                  "Memproses...",
                                                  style: TextStyle(
                                                    fontSize: buttonFontSize,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              )
                                            : Text(
                                                "Submit",
                                                style: TextStyle(
                                                  fontSize: buttonFontSize,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =========================
  // Helper UI
  // =========================
  Widget _buildInfoRow(
    BuildContext context, {
    required String label,
    required String value,
    required AppSizes sizes,
    bool isTotal = false,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final bodyFontSize = switch (device) {
      DeviceSize.mobileSmall => sizes.body - 1,
      DeviceSize.mobile => sizes.body,
      DeviceSize.tablet => sizes.body + 1,
      DeviceSize.desktop => sizes.body + 2,
    };

    final labelStyle = TextStyle(
      fontSize: bodyFontSize,
      fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
      color: Colors.grey.shade800,
    );

    final valueStyle = TextStyle(
      fontSize: bodyFontSize,
      fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
      color: isTotal ? Colors.orange.shade800 : Colors.grey.shade900,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: labelStyle)),
          const SizedBox(width: 12),
          Text(value, style: valueStyle),
        ],
      ),
    );
  }

  Widget _buildDatePickerField(BuildContext context, AppSizes sizes) {
    final device = ResponsiveHelper.deviceSize(context);
    final bodyFontSize = switch (device) {
      DeviceSize.mobileSmall => sizes.body - 1,
      DeviceSize.mobile => sizes.body,
      DeviceSize.tablet => sizes.body + 1,
      DeviceSize.desktop => sizes.body + 2,
    };

    final isWeekend = _isWeekend(_selectedDate);

    return InkWell(
      onTap: _pickDate,
      borderRadius: BorderRadius.circular(sizes.radius),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Tanggal',
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isWeekend
                      ? Colors.orange.shade100
                      : Colors.green.shade100,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isWeekend ? 'Weekend' : 'Weekday',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isWeekend
                        ? Colors.orange.shade800
                        : Colors.green.shade800,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.calendar_today),
              const SizedBox(width: 8),
            ],
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                DateFormat('dd MMMM yyyy', 'id_ID').format(_selectedDate),
                style: TextStyle(fontSize: bodyFontSize + 1),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterField(
    BuildContext context, {
    required String label,
    required int value,
    required int min,
    int? max,
    required AppSizes sizes,
    required ValueChanged<int> onChanged,
  }) {
    final device = ResponsiveHelper.deviceSize(context);

    final double bodyFontSize = switch (device) {
      DeviceSize.mobileSmall => sizes.body - 1,
      DeviceSize.mobile => sizes.body,
      DeviceSize.tablet => sizes.body + 1,
      DeviceSize.desktop => sizes.body + 2,
    };

    final double iconSize = switch (device) {
      DeviceSize.mobileSmall => 20,
      DeviceSize.mobile => 24,
      DeviceSize.tablet => 26,
      DeviceSize.desktop => 26,
    };

    final double numberSize = bodyFontSize + 2;

    final ctrl = TextEditingController(text: value.toString());

    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.remove_circle_outline, size: iconSize),
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          Expanded(
            child: TextField(
              controller: ctrl,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                fontSize: numberSize,
                fontWeight: FontWeight.w800,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (txt) {
                final v = _parseQty(txt, fallback: value);
                final clamped = _clampInt(v, min: min, max: max);
                if (clamped != value) onChanged(clamped);
              },
              onSubmitted: (txt) {
                final v = _parseQty(txt, fallback: value);
                final clamped = _clampInt(v, min: min, max: max);
                onChanged(clamped);
              },
            ),
          ),
          IconButton(
            icon: Icon(Icons.add_circle_outline, size: iconSize),
            onPressed: (max == null || value < max)
                ? () => onChanged(value + 1)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildAddOnsSection(
    BuildContext context,
    AppSizes sizes,
    NumberFormat priceFormatter,
  ) {
    final device = ResponsiveHelper.deviceSize(context);
    final bodyFontSize = switch (device) {
      DeviceSize.mobileSmall => sizes.body - 1,
      DeviceSize.mobile => sizes.body,
      DeviceSize.tablet => sizes.body + 1,
      DeviceSize.desktop => sizes.body + 2,
    };

    if (_loadingAddOns) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (_addOns.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Tidak ada add-ons tersedia',
          style: TextStyle(fontSize: bodyFontSize, color: Colors.grey.shade600),
        ),
      );
    }

    final addOnTotal = _calcAddOnTotal();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shopping_bag, color: Colors.orange.shade700, size: 20),
              const SizedBox(width: 8),
              Text(
                'Add-Ons (Opsional)',
                style: TextStyle(
                  fontSize: bodyFontSize + 1,
                  fontWeight: FontWeight.w600,
                  color: Colors.orange.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._addOns.map((a) {
            final id = _asInt((a as dynamic).id);
            final qty = _addonQty[id] ?? 0;

            final normalPrice = _asInt((a as dynamic).price);
            final effectivePrice = _asInt((a as dynamic).effectivePrice);
            final showPrice = (effectivePrice > 0)
                ? effectivePrice
                : normalPrice;

            final inPromo =
                ((a as dynamic).isInPromoPeriod == true) &&
                effectivePrice > 0 &&
                normalPrice > 0 &&
                effectivePrice < normalPrice;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (a as dynamic).name?.toString() ?? '-',
                          style: TextStyle(
                            fontSize: bodyFontSize,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (inPromo) ...[
                          Row(
                            children: [
                              Text(
                                priceFormatter.format(normalPrice),
                                style: TextStyle(
                                  fontSize: bodyFontSize - 2,
                                  color: Colors.grey.shade600,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${priceFormatter.format(effectivePrice)} (PROMO)',
                                style: TextStyle(
                                  fontSize: bodyFontSize - 1,
                                  color: Colors.red.shade700,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          Text(
                            priceFormatter.format(showPrice),
                            style: TextStyle(
                              fontSize: bodyFontSize - 1,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.remove_circle_outline,
                          size: 24,
                          color: qty > 0 ? Colors.orange : Colors.grey,
                        ),
                        onPressed: qty > 0
                            ? () {
                                setState(() => _addonQty[id] = qty - 1);
                                _recalculateTotal();
                              }
                            : null,
                      ),
                      SizedBox(
                        width: 32,
                        child: Text(
                          '$qty',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: bodyFontSize + 1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.add_circle_outline,
                          size: 24,
                          color: Colors.orange,
                        ),
                        onPressed: () {
                          setState(() => _addonQty[id] = qty + 1);
                          _recalculateTotal();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          const Divider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Add-Ons:',
                style: TextStyle(
                  fontSize: bodyFontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                priceFormatter.format(addOnTotal),
                style: TextStyle(
                  fontSize: bodyFontSize + 1,
                  fontWeight: FontWeight.w700,
                  color: Colors.orange.shade800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
