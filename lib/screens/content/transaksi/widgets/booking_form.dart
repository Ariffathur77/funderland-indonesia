import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:intl/intl.dart';
import 'package:universal_html/html.dart' as html;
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
import 'package:funderland_indonesia/models/event_add_on.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/models/event_package.dart';
import 'package:funderland_indonesia/models/event_price_schedule.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/repositories/event_package_repository.dart';
import 'package:funderland_indonesia/repositories/event_price_schedule_repository.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';

class BookingForm extends StatefulWidget {
  final EventManagement event;
  final Transaction? transaction;
  final String paymentMethod;
  final DateTime? initialDate;
  final Set<String> holidayDates;

  const BookingForm({
    super.key,
    required this.event,
    required this.paymentMethod,
    this.transaction,
    this.initialDate,
    this.holidayDates = const {},
  });

  @override
  State<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<BookingForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneController;

  String? _customerName;
  final bool _isPrinting = false;
  bool _isSubmitting = false;
  bool _submitLocked = false;

  bool _sendEmailReceipt = false;
  late final TextEditingController _emailController;

  // ✅ [BARU] WA override
  bool _sendWaReceipt = false;
  late final TextEditingController _waController;

  // ✅ [BARU] Override PIN untuk booking di luar jam operasional (22:00-08:00)
  bool _needsOverridePin = false;
  final TextEditingController _overridePinController = TextEditingController();

  int _ticketQuantity = 0;
  int _companionQuantity = 0;
  late DateTime _selectedDate;

  int _totalPrice = 0;
  bool _payTriggered = false;

  bool _isCustomerLogin = false;
  bool _isStaffLogin = false;

  String? _pendingOrderId;

  // ─── Add-Ons ────────────────────────────────────────────
  List<EventAddOn> _addOns = [];
  final Map<int, int> _addonQty = {};
  bool _loadingAddOns = false;

  // ─── [NEW] Packages ─────────────────────────────────────
  List<EventPackage> _packages = [];
  bool _loadingPackages = false;

  /// ID paket yang sedang dipilih (null = tidak pakai paket)
  int? _selectedPackageId;

  // ─── [NEW] Price Schedules ──────────────────────────────
  late final EventPriceScheduleRepository _scheduleRepo;
  List<EventPriceSchedule> _schedules = [];

  // Anti double handle success
  String? _handledSuccessOrderId;

  static const String _localAgentBase = 'http://127.0.0.1:8080';
  static const String _printApiBase = 'https://funderlandindonesia.com';
  static const String _defaultPrintApiKey =
      'pbapi_620b90ea8d01b40d4275a093b87d08f7d8f23a240a6e9607fb4236d0';

  // =========================================================
  // GETTERS
  // =========================================================

  EventPackage? get _selectedPackage {
    if (_selectedPackageId == null) return null;
    try {
      return _packages.firstWhere((p) => p.id == _selectedPackageId);
    } catch (_) {
      return null;
    }
  }

  /// Harga add-on efektif (promo/normal) per ID
  Map<int, int> get _addOnPriceMap {
    return {
      for (final a in _addOns)
        _asInt((a as dynamic).id): () {
          final eff = _asInt((a as dynamic).effectivePrice);
          final normal = _asInt((a as dynamic).price);
          return (eff > 0) ? eff : normal;
        }(),
    };
  }

  // =========================================================
  // HELPERS
  // =========================================================

  String _getOrderId(dynamic booking) {
    if (booking is BookingResponse) {
      return booking.orderId;
    }
    try {
      final map = booking as Map<String, dynamic>;
      return (map['order_id'] ?? map['orderId'] ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  String _getBookingId(dynamic booking) {
    if (booking is BookingResponse) {
      return 'booking-${booking.id}';
    }
    try {
      final map = booking as Map<String, dynamic>;
      final id = (map['id'] ?? '').toString().trim();
      return id.isNotEmpty ? 'booking-$id' : '';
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

  String? _getBearerToken() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) return authState.token;
    } catch (_) {}
    return null;
  }

  int _asInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  Future<String> _getPrintApiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedKey = prefs.getString('print_api_key');
      if (savedKey != null && savedKey.isNotEmpty) {
        return savedKey;
      }
    } catch (e) {
      debugPrint('[PRINT] Error loading API key from prefs: $e');
    }
    return _defaultPrintApiKey;
  }

  String _normalizePaymentMethod(String v) => v
      .trim()
      .toUpperCase()
      .replaceAll('_', '-')
      .replaceAll(RegExp(r'\s+'), '-');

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

  bool get _shouldAutoPrintNow => _isTunaiOrNonTunai;

  bool get _hasSelectedAddOns {
    if (_selectedPackage != null) return true;
    return _addonQty.values.any((qty) => qty > 0);
  }

  bool get _canSubmit =>
      _ticketQuantity > 0 || _companionQuantity > 0 || _hasSelectedAddOns;

  DateTime _dateOnly(DateTime d) {
    final local = d.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  bool _isWithinEventRange(DateTime date) {
    final d = _dateOnly(date);
    final start = _dateOnly(widget.event.startDate);
    final end = _dateOnly(widget.event.endDate);
    return !d.isBefore(start) && !d.isAfter(end);
  }
  // =========================================================
  // INIT / DISPOSE
  // =========================================================

  @override
  void initState() {
    super.initState();

    String initialPhone = '';
    String initialEmail = '';

    try {
      final st = context.read<CustomerAuthBloc>().state;
      if (st is CustomerAuthAuthenticated) {
        _isCustomerLogin = true;
        initialPhone = st.user.phone ?? '';
        initialEmail = st.user.email ?? '';
        _customerName = st.user.name;
      }
    } catch (_) {}

    try {
      final st = context.read<AuthBloc>().state;
      if (st is AuthAuthenticated) _isStaffLogin = true;
    } catch (_) {}

    _phoneController = TextEditingController(text: initialPhone);
    _emailController = TextEditingController(text: initialEmail);
    // ✅ [BARU] WA controller mulai kosong (nomor override, bukan nomor utama)
    _waController = TextEditingController();

    final api = context.read<ApiClient>();
    _scheduleRepo = EventPriceScheduleRepository(api);

    final now = DateTime.now();
    if (widget.initialDate != null) {
      _selectedDate = widget.initialDate!;
    } else if (now.isBefore(widget.event.startDate)) {
      _selectedDate = widget.event.startDate;
    } else if (now.isAfter(widget.event.endDate)) {
      _selectedDate = widget.event.endDate;
    } else {
      _selectedDate = now;
    }

    if (_effectivePaymentMethod == 'TUNAI' &&
        widget.event.cashEnabled != true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Event ini tidak mengizinkan pembayaran tunai.'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.of(context, rootNavigator: true).pop();
      });
      return;
    }

    if (_isTunaiOrNonTunai) {
      _loadAddOns();
      _loadPackages();
      _loadSchedules();
      if (!_isCustomerLogin) _phoneController.text = '';
    }

    _recalculateTotal();

    if (_isStaffLogin &&
        _normalizePaymentMethod(widget.paymentMethod) == 'MIDTRANS') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mode staff: Midtrans nonaktif. Dipakai NON-TUNAI.'),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _waController.dispose();
    _overridePinController.dispose(); // ✅ [BARU]
    super.dispose();
  }

  // =========================================================
  // LOADERS
  // =========================================================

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
      if (mounted) setState(() => _loadingAddOns = false);
    }
  }

  Future<void> _loadPackages() async {
    setState(() {
      _loadingPackages = true;
      _packages = [];
    });
    try {
      final api = context.read<ApiClient>();
      final repo = EventPackageRepository(api);
      final list = await repo.listPackages(widget.event.id);
      if (!mounted) return;
      setState(() {
        _packages = list.where((p) => p.isActive).toList();
        _loadingPackages = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPackages = false);
    }
  }

  Future<void> _loadSchedules() async {
    final eventId = widget.event.id;
    if (eventId <= 0) return;
    setState(() {
      _schedules = [];
    });
    try {
      final list = await _scheduleRepo.list(eventId);
      if (!mounted) return;
      setState(() => _schedules = list);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal load schedules: $e')));
    } finally {
      if (mounted) {}
    }
  }

  // =========================================================
  // PACKAGE LOGIC
  // =========================================================

  void _selectPackage(int? packageId) {
    setState(() {
      if (_selectedPackageId == packageId) {
        _selectedPackageId = null;
      } else {
        _selectedPackageId = packageId;
      }
    });
    _recalculateTotal();
  }

  int _calcPackageAddOnsPrice() {
    final pkg = _selectedPackage;
    if (pkg == null) return 0;
    return pkg.computeFinalAddOnsPrice(_addOnPriceMap);
  }

  int _calcIndividualAddOnTotal() {
    if (_selectedPackage != null) {
      return 0;
    }
    int total = 0;
    for (final a in _addOns) {
      final id = _asInt((a as dynamic).id);
      final qty = _addonQty[id] ?? 0;
      if (qty <= 0) continue;
      final prices = _addOnPriceMap;
      total += qty * (prices[id] ?? 0);
    }
    return total;
  }

  List<Map<String, dynamic>> _getAddOnSelections() {
    final pkg = _selectedPackage;
    if (pkg != null) {
      return pkg.items
          .map(
            (it) => {
              'add_on_id': it.addOnId,
              'qty': it.quantity,
              'package_id': pkg.id,
              'package_name': pkg.name,
            },
          )
          .toList();
    }
    final out = <Map<String, dynamic>>[];
    _addonQty.forEach((id, qty) {
      if (qty > 0) out.add({'add_on_id': id, 'qty': qty});
    });
    return out;
  }

  // =========================================================
  // PRICE LOGIC
  // =========================================================

  bool _isPremiumDay(DateTime date) {
    return date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
  }

  EventPriceSchedule? _activeScheduleFor(DateTime date) {
    final schedules = _schedules.isNotEmpty
        ? _schedules
        : widget.event.priceSchedules;
    if (schedules.isEmpty) return null;
    for (final s in schedules) {
      if (s.isActiveOn(date)) return s;
    }
    return null;
  }

  bool _promoActive(EventManagement e, DateTime date) {
    if (!e.promoEnabled) return false;
    if (e.promoStartDate == null || e.promoEndDate == null) return false;

    final d = DateTime(date.year, date.month, date.day);
    final start = e.promoStartDate!.toLocal();
    final end = e.promoEndDate!.toLocal();
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);

    return !d.isBefore(startDay) && !d.isAfter(endDay);
  }

  int _regularBasePrice(EventManagement e, DateTime date) {
    final schedule = _activeScheduleFor(date);
    if (schedule != null) {
      return schedule.weekendPrice ?? schedule.ticketPrice ?? 0;
    }

    final isPremium = _isPremiumDay(date);
    final dayType = isPremium ? 'weekend' : 'weekday';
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
    return isPremium
        ? (weekend > 0 ? weekend : weekday)
        : (weekday > 0 ? weekday : weekend);
  }

  int _regularPrice(DateTime date) {
    final e = widget.event;
    if (_promoActive(e, date)) {
      final pNormal = e.promoPrice ?? 0;
      final pWeekend = e.promoWeekendPrice ?? 0;
      final promoFinal = _isPremiumDay(date)
          ? (pWeekend > 0 ? pWeekend : pNormal)
          : pNormal;
      if (promoFinal > 0) return promoFinal;
    }

    return _regularBasePrice(e, date);
  }

  int _companionUnitPrice(DateTime date) {
    final e = widget.event;

    final schedule = _activeScheduleFor(date);
    if (schedule != null) {
      return schedule.companionWeekendPrice ??
          schedule.companionTicketPrice ??
          0;
    }

    final isW = _isPremiumDay(date);
    final weekday = e.companionTicketPrice ?? 0;
    final weekend = e.companionWeekendPrice ?? 0;
    return isW
        ? (weekend > 0 ? weekend : weekday)
        : (weekday > 0 ? weekday : weekend);
  }

  int _calcCompanionTotal(DateTime date, int companionQty, int ticketQty) {
    if (companionQty <= 0) return 0;

    final unitPrice = _companionUnitPrice(date);

    if (widget.event.freeCompanion == true) {
      final freeCount = ticketQty.clamp(0, companionQty);
      final paidCount = (companionQty - freeCount).clamp(0, companionQty);
      return paidCount * unitPrice;
    } else {
      return companionQty * unitPrice;
    }
  }

  int _calcTotalPrice(DateTime date, int ticketQty, int companionQty) {
    final ticketTotal = ticketQty * _regularPrice(date);
    final companionTotal = _calcCompanionTotal(date, companionQty, ticketQty);
    final addOnTotal = _selectedPackage != null
        ? _calcPackageAddOnsPrice()
        : _calcIndividualAddOnTotal();
    return ticketTotal + companionTotal + addOnTotal;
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

  // =========================================================
  // SUBMIT
  // =========================================================

  void _submitByEnter() {
    if (!mounted || _isPrinting || _isSubmitting) return;
    final st = context.read<BookingBloc>().state;
    if (st is BookingLoading || st is BookingPayLoading) return;
    _submitBooking();
  }

  Future<void> _submitTunaiOrNonTunai() async {
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    if (_formKey.currentState?.validate() != true) return;

    if (!_isWithinEventRange(_selectedDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Tanggal booking tidak valid"),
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
      sendWhatsapp: phone.isNotEmpty,
      overridePin: _needsOverridePin
          ? _overridePinController.text.trim()
          : null,
    );

    _payTriggered = false;
    context.read<BookingBloc>().add(SubmitBooking(bookingData));
  }

  // =========================================================
  // SUCCESS POPUP
  // =========================================================

  Map<String, String> _extractSuccessInfo(
    dynamic booking, {
    required String fallbackEventName,
    required DateTime fallbackDate,
    required int fallbackTotal,
    required String? fallbackKasir,
  }) {
    String id = '-';
    String orderId = '-';
    String eventName = fallbackEventName;
    DateTime? tanggal = fallbackDate;
    int total = fallbackTotal;
    String kasir = fallbackKasir ?? '-';

    try {
      if (booking is Map<String, dynamic>) {
        id = (booking['id'] ?? id).toString();
        orderId = (booking['order_id'] ?? orderId).toString();

        final em = booking['event_management'];
        if (em is Map && em['name'] != null) {
          eventName = em['name'].toString();
        }

        final bd = booking['booking_date'];
        if (bd != null) {
          try {
            tanggal = DateTime.parse(bd.toString());
          } catch (_) {}
        }

        final ta = booking['total_amount'];
        if (ta != null) total = _asInt(ta);

        final cn = booking['cashier_name'];
        if (cn != null && cn.toString().isNotEmpty) kasir = cn.toString();
      } else {
        // fallback untuk objek model (BookingResponse dll) via dynamic
        try {
          final dyn = booking as dynamic;
          id = (dyn.id ?? id).toString();
        } catch (_) {}
        try {
          final dyn = booking as dynamic;
          orderId = (dyn.orderId ?? orderId).toString();
        } catch (_) {}
        try {
          final dyn = booking as dynamic;
          final em = dyn.eventManagement;
          if (em != null) eventName = (em.name ?? eventName).toString();
        } catch (_) {}
        try {
          final dyn = booking as dynamic;
          final bd = dyn.bookingDate;
          if (bd is DateTime) tanggal = bd;
        } catch (_) {}
        try {
          final dyn = booking as dynamic;
          final ta = dyn.totalAmount;
          if (ta != null) total = _asInt(ta);
        } catch (_) {}
        try {
          final dyn = booking as dynamic;
          final cn = dyn.cashierName;
          if (cn != null && cn.toString().isNotEmpty) kasir = cn.toString();
        } catch (_) {}
      }
    } catch (_) {}

    return {
      'id': id,
      'order_id': orderId,
      'event_name': eventName,
      'tanggal': tanggal != null
          ? DateFormat('d MMMM yyyy', 'id_ID').format(tanggal)
          : '-',
      'total': _formatCurrency(total),
      'kasir': kasir,
    };
  }

  Widget _successRow(
    String label,
    String value, {
    bool isLast = false,
    Color? valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(color: Color(0xFFEFE5D0), width: 0.5),
              ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: Color(0xFF8A7A5C)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: valueColor ?? const Color(0xFF2C2416),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showBookingSuccessDialog({
    required BuildContext context,
    required NavigatorState formNavigator,
    required dynamic booking,
    required String capturedEventName,
    required DateTime capturedDate,
    required int capturedTotal,
    required String? capturedKasirName,
  }) async {
    if (!mounted) return;

    final info = _extractSuccessInfo(
      booking,
      fallbackEventName: capturedEventName,
      fallbackDate: capturedDate,
      fallbackTotal: capturedTotal,
      fallbackKasir: capturedKasirName,
    );

    await showDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (dialogCtx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: 340,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          decoration: const BoxDecoration(
            color: Color(0xFFFBF3E7),
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check,
                  color: Colors.green.shade700,
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Booking berhasil dibuat',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C2416),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Order ID ${info['order_id']}',
                style: TextStyle(fontSize: 13, color: Colors.brown.shade400),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE8DCC5)),
                ),
                child: Column(
                  children: [
                    _successRow('ID transaksi', info['id']!),
                    _successRow('Event', info['event_name']!),
                    _successRow('Tanggal', info['tanggal']!),
                    _successRow(
                      'Total harga',
                      info['total']!,
                      valueColor: Colors.orange.shade800,
                    ),
                    _successRow('Kasir', info['kasir']!, isLast: true),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(dialogCtx).pop();
                    formNavigator.pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Tutup',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitBooking() async {
    if (!mounted) return;
    if (_isSubmitting) return;
    if (_submitLocked) return;
    _submitLocked = true;

    setState(() => _isSubmitting = true);

    try {
      FocusScope.of(context).unfocus();
      if (_formKey.currentState?.validate() != true) {
        setState(() => _isSubmitting = false);
        return;
      }

      if (!_canSubmit) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pilih minimal 1 tiket atau add-ons untuk melanjutkan',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        setState(() => _isSubmitting = false);
        return;
      }

      if (!_isWithinEventRange(_selectedDate)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Tanggal booking tidak valid"),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isSubmitting = false);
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
          sendWhatsapp: true,
        );
        _payTriggered = false;
        context.read<BookingBloc>().add(SubmitBooking(bookingData));
        return;
      }

      await _submitTunaiOrNonTunai();
    } catch (e) {
      if (mounted) setState(() => _isSubmitting = false);
      rethrow;
    }
  }

  // =========================================================
  // DATE PICKER
  // =========================================================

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
    if (!mounted || picked == null || picked == _selectedDate) return;
    final normalized = DateTime(picked.year, picked.month, picked.day);
    setState(() => _selectedDate = normalized);
    _recalculateTotal();
  }

  // =========================================================
  // MISC
  // =========================================================

  Future<bool> _openExternalSafariSafe(String url) async {
    if (kIsWeb) {
      try {
        html.window.location.href = url;
        return true;
      } catch (e) {
        return false;
      }
    }
    return await _openExternal(url);
  }

  Future<bool> _openExternal(String url) async {
    try {
      final u = url.trim().toLowerCase();
      if (u.startsWith('whatsapp:') ||
          u.contains('wa.me') ||
          u.contains('api.whatsapp.com'))
        return false;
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
    return m.contains('belum terdaftar') ||
        m.contains('register terlebih dahulu') ||
        m.contains('silakan register') ||
        m.contains('tidak ditemukan di sistem') ||
        (m.contains('nomor whatsapp') && m.contains('tidak ditemukan'));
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

  String? _validateEmail(String? v) {
    if (!_sendEmailReceipt) return null;
    final raw = (v ?? '').trim();
    if (raw.isEmpty) return 'Email wajib diisi jika ingin kirim struk';
    final emailRegex = RegExp(r'^[\w\.\-+]+@[\w\-]+\.[\w\-\.]+$');
    if (!emailRegex.hasMatch(raw)) return 'Format email tidak valid';
    return null;
  }

  // ✅ [BARU] Validasi nomor WA override
  String? _validateWaOverride(String? v) {
    if (!_sendWaReceipt) return null;
    final raw = (v ?? '').trim();
    if (raw.isEmpty) return 'No. WhatsApp wajib diisi';
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 9) return 'No. WhatsApp terlalu pendek';
    final ok =
        digits.startsWith('08') ||
        digits.startsWith('8') ||
        digits.startsWith('62');
    if (!ok) return 'Format tidak valid (contoh: 08xxxx / 628xxxx)';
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

  String? _getKasirName() {
    try {
      final st = context.read<AuthBloc>().state;
      if (st is AuthAuthenticated) return st.user.name;
    } catch (_) {}
    return null;
  }

  Future<void> _printWithPrintNodeDirectNoState({
    required List<String> mainTicketQrs,
    required List<String> companionQrs,
    required List<Map<String, dynamic>> addOnQrItems,
    required String eventName,
    required String orderId,
    required String customerName,
    required DateTime bookingDate,
    required ScaffoldMessengerState scaffoldMsg,
    String? kasirName,
    String? paymentMethod,
    int? paymentTotal,
    List<Map<String, dynamic>> strucDetails = const [],
  }) async {
    final bool hasAnyQr =
        mainTicketQrs.isNotEmpty ||
        companionQrs.isNotEmpty ||
        addOnQrItems.isNotEmpty;
    if (!hasAnyQr) return;

    try {
      String? instanceId;
      try {
        final instanceRes = await http
            .get(Uri.parse('$_localAgentBase/api/instance'))
            .timeout(const Duration(seconds: 5));
        if (instanceRes.statusCode == 200) {
          final data = jsonDecode(instanceRes.body) as Map<String, dynamic>;
          instanceId = data['instance_id'] as String?;
        }
      } catch (_) {}

      if (instanceId == null || instanceId.isEmpty) {
        scaffoldMsg.showSnackBar(
          const SnackBar(
            content: Text('Printer agent tidak terdeteksi.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final apiKey = await _getPrintApiKey();
      final token = _getBearerToken();
      final agentHeaders = <String, String>{
        'Accept': 'application/json',
        'X-Instance-Id': instanceId,
        'X-API-Key': apiKey,
      };
      if (token != null && token.isNotEmpty) {
        agentHeaders['Authorization'] = 'Bearer $token';
      }

      final agentRes = await http
          .get(
            Uri.parse('$_printApiBase/api/v1/printbridge/agents/my-device'),
            headers: agentHeaders,
          )
          .timeout(const Duration(seconds: 15));

      if (agentRes.statusCode != 200) {
        scaffoldMsg.showSnackBar(
          SnackBar(
            content: Text(
              'Printer agent tidak ditemukan (${agentRes.statusCode}).',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final body = jsonDecode(agentRes.body) as Map<String, dynamic>;
      final ok = body['ok'] as bool? ?? false;
      if (!ok) {
        scaffoldMsg.showSnackBar(
          SnackBar(
            content: Text(
              body['message'] as String? ?? 'Agent tidak terdeteksi',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final agent = body['agent'] as Map<String, dynamic>;
      final agentName = agent['name'] as String? ?? '';
      final isOnline = agent['online'] == true;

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
      final defaultPrinter =
          (rawDefault != null &&
              rawDefault.isNotEmpty &&
              printerNames.contains(rawDefault))
          ? rawDefault
          : (printerNames.isNotEmpty ? printerNames.first : null);

      if (agentName.isEmpty || !isOnline) {
        scaffoldMsg.showSnackBar(
          SnackBar(
            content: Text(
              agentName.isEmpty
                  ? 'Nama agent tidak ditemukan'
                  : 'Printer agent offline.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (defaultPrinter == null || defaultPrinter.isEmpty) {
        scaffoldMsg.showSnackBar(
          const SnackBar(
            content: Text('Printer belum terhubung.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final int totalItems =
          mainTicketQrs.length + companionQrs.length + addOnQrItems.length;
      final List<Map<String, dynamic>> items = [];
      int counter = 0;

      String cleanQr(String raw) =>
          raw.replaceAll('(', '').replaceAll(')', '').trim();

      final bool isFree = widget.event.freeCompanion == true;
      final int freeCount = isFree
          ? mainTicketQrs.length.clamp(0, companionQrs.length)
          : 0;
      final int companionUnitPrice = _companionUnitPrice(_selectedDate);

      for (final qr in mainTicketQrs) {
        counter++;
        items.add({
          'qr_code': '(${cleanQr(qr)})',
          'ticket_type': 'U',
          'ticket_number': '$counter/$totalItems',
          'price': _regularPrice(_selectedDate),
          'qty': 1,
        });
      }

      for (int i = 0; i < companionQrs.length; i++) {
        counter++;
        final isThisOneFree = i < freeCount;
        items.add({
          'qr_code': '(${cleanQr(companionQrs[i])})',
          'ticket_type': 'P',
          'ticket_number': '$counter/$totalItems',
          'price': isThisOneFree ? 0 : companionUnitPrice,
          'qty': 1,
        });
      }

      for (final ao in addOnQrItems) {
        counter++;
        items.add({
          'qr_code': '(${cleanQr(ao['qr_code'] as String)})',
          'ticket_type': 'A',
          'ticket_number': '$counter/$totalItems',
          'price': _asInt(ao['price']),
          'qty': 1,
          // ✅ FIX: tambah name agar nama add-on tampil di struk
          'name':
              (ao['name']?.toString().isNotEmpty == true
                      ? ao['name']
                      : ao['add_on_name'] ?? 'Add-On')
                  .toString(),
        });
      }

      final printHeaders = <String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'X-API-Key': apiKey,
      };
      if (token != null && token.isNotEmpty) {
        printHeaders['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .post(
            Uri.parse('$_printApiBase/api/v1/printbridge/print/multi'),
            headers: printHeaders,
            body: jsonEncode({
              'agent_name': agentName,
              'printer': defaultPrinter,
              'paper': 'qr_5x5cm_centered',
              'copies': 1,
              'event_name': orderId.isNotEmpty
                  ? '$orderId | $eventName'
                  : eventName,
              'booking_date': DateFormat('yyyy-MM-dd').format(bookingDate),
              'items': items,
              'options': {
                'page_break_between_items': true,
                'continuous_print': false,
              },
              if (kasirName != null && kasirName.isNotEmpty)
                'kasir_name': kasirName,
              if (paymentMethod != null && paymentMethod.isNotEmpty)
                'payment_method': paymentMethod,
              if (paymentTotal != null) 'payment': {'total': paymentTotal},
              if (strucDetails.isNotEmpty) 'struc_details': strucDetails,
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200 || response.statusCode == 201) {
        scaffoldMsg.showSnackBar(
          SnackBar(
            content: Text('Print $totalItems QR dikirim ke $defaultPrinter'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        final respBody = jsonDecode(response.body);
        final errorMsg =
            respBody['error'] ??
            respBody['message'] ??
            'Status ${response.statusCode}';
        scaffoldMsg.showSnackBar(
          SnackBar(
            content: Text('Gagal print QR: $errorMsg'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      scaffoldMsg.showSnackBar(
        SnackBar(content: Text('Error print: $e'), backgroundColor: Colors.red),
      );
    }
  }

  String _getTicketPriceDisplay() {
    final price = _regularPrice(_selectedDate);
    final schedule = _activeScheduleFor(_selectedDate);
    final dayType = schedule != null
        ? "harga spesial"
        : (_isPremiumDay(_selectedDate) ? "weekend" : "weekday");
    return "${_formatCurrency(price)} ($dayType)";
  }

  String _getCompanionPriceDisplay() {
    final unitPrice = _companionUnitPrice(_selectedDate);
    final schedule = _activeScheduleFor(_selectedDate);
    final dayType = schedule != null
        ? "harga spesial"
        : (_isPremiumDay(_selectedDate) ? "weekend" : "weekday");

    if (widget.event.freeCompanion == true) {
      if (_companionQuantity == 0) {
        return "1 gratis/tiket utama, selanjutnya ${_formatCurrency(unitPrice)} ($dayType)";
      }
      final freeCount = _ticketQuantity.clamp(0, _companionQuantity);
      final paidCount = (_companionQuantity - freeCount).clamp(
        0,
        _companionQuantity,
      );
      if (paidCount == 0) return "$freeCount gratis semua";
      return "$freeCount gratis + $paidCount bayar × ${_formatCurrency(unitPrice)}";
    } else {
      if (_companionQuantity == 0) {
        return "Berbayar ${_formatCurrency(unitPrice)} ($dayType)";
      }
      return "$_companionQuantity pendamping × ${_formatCurrency(unitPrice)} = ${_formatCurrency(_companionQuantity * unitPrice)}";
    }
  }

  String _formatCurrency(int amount) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(amount);

  // =========================================================
  // BUILD
  // =========================================================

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
          _submitLocked = false;
          if (mounted) setState(() => _isSubmitting = false);

          final msg = state.message;

          // ✅ [BARU] Kalau backend minta PIN otorisasi, munculkan field-nya
          if (msg.toLowerCase().contains('pin otorisasi')) {
            if (mounted) setState(() => _needsOverridePin = true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg), backgroundColor: Colors.red),
            );
            return;
          }

          if (_isMidtransPayment && _looksLikeUnregisteredCustomerError(msg)) {
            _showUnregisteredDialog(msg);
            return;
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: Colors.red),
          );
          return;
        }

        Future<void> handleStaffSuccess(dynamic booking) async {
          final String orderId = _getOrderId(booking);
          if (orderId.isNotEmpty && _handledSuccessOrderId == orderId) return;
          _handledSuccessOrderId = orderId;
          _submitLocked = false;
          _pendingOrderId = orderId.isNotEmpty ? orderId : null;

          final bookingRepo = RepositoryProvider.of<BookingRepository>(context);
          final salesBloc = context.read<SalesHistoryBloc>();
          final scaffoldMsg = ScaffoldMessenger.of(context);
          final navigator = Navigator.of(context, rootNavigator: true);
          final bookingId = _getBookingId(booking);
          final shouldPrint = _shouldAutoPrintNow;
          final capturedEventName = widget.event.name;
          final capturedDate = _selectedDate;
          final capturedCustomerName = _customerName ?? '';
          final capturedTotal = _totalPrice;
          final capturedPaymentMethod = _effectivePaymentMethod;
          final capturedKasirName = _getKasirName();

          // capture email
          final capturedSendEmail =
              _sendEmailReceipt && _emailController.text.trim().isNotEmpty;
          final capturedEmail = _emailController.text.trim();

          // ✅ [BARU] capture WA override
          final capturedSendWa =
              _sendWaReceipt && _waController.text.trim().isNotEmpty;
          final capturedWaPhone = _waController.text.trim();

          List<dynamic> bookingAddOns = [];
          try {
            if (booking is BookingResponse) {
              bookingAddOns = (booking as dynamic).addOns ?? [];
            } else if (booking is Map<String, dynamic>) {
              bookingAddOns = (booking['add_ons'] as List?) ?? [];
            }
          } catch (_) {}

          // Refresh history
          salesBloc
            ..add(const ClearSalesHistoryCache())
            ..add(
              LoadSalesHistory(
                mode: SalesHistoryMode.paid,
                page: 1,
                pageSize: 20,
                forceRefresh: true,
              ),
            );

          // Print DULU (sebelum pop)
          if (shouldPrint) {
            try {
              final tx = await bookingRepo.getTransactionByOrderId(orderId);

              final List<String> mainTicketQrs = [];
              final List<String> companionQrs = [];
              final List<Map<String, dynamic>> addOnQrItems = [];
              final List<Map<String, dynamic>> strucDetails = [];

              for (final detail in tx.details) {
                // Skip detail yang tidak punya tiket utama sama sekali
                // Backend kadang kirim companion berbayar sebagai detail terpisah
                final hasMainTickets = detail.tickets.any(
                  (t) => !t.isCompanion,
                );
                final hasAnyTickets = detail.tickets.isNotEmpty;

                // Kalau detail ini punya tiket tapi semua companion → skip
                if (hasAnyTickets && !hasMainTickets) continue;

                // Kalau qty utama 0 dan ada companion → skip
                if (detail.qty == 0 && (detail.companionQty ?? 0) > 0) continue;

                final ticketsList = detail.tickets;
                final mainQtyForDetail = detail.qty;

                for (int i = 0; i < ticketsList.length; i++) {
                  final qrCode = ticketsList[i].qrCodeSafe.trim();
                  if (qrCode.isEmpty) continue;
                  final isCompanionTicket = i >= mainQtyForDetail;
                  if (isCompanionTicket) {
                    companionQrs.add(qrCode);
                  } else {
                    mainTicketQrs.add(qrCode);
                  }
                }

                strucDetails.add({
                  'type': 'ticket',
                  'name': detail.saleEvent.name,
                  'qty': detail.qty,
                  'companion_qty': detail.companionQty,
                  'price': detail.priceAtTransaction,
                  'companion_price': detail.companionPriceAtTransaction,
                  'total': detail.total,
                });
              }

              for (final addOn in tx.addOns) {
                final qrCode = (addOn['qr_code'] ?? '').toString().trim();
                // ✅ FIX: fallback ke add_on_name kalau name kosong
                final name =
                    (addOn['name']?.toString().isNotEmpty == true
                            ? addOn['name']
                            : addOn['add_on_name'] ?? '-')
                        .toString();
                final price = _asInt(addOn['price_at_transaction']);
                final qty = _asInt(addOn['qty'] ?? 1);

                if (qrCode.isNotEmpty) {
                  addOnQrItems.add({
                    'qr_code': qrCode,
                    'name': name,
                    'price': price,
                  });
                }

                strucDetails.add({
                  'type': 'addon',
                  'name': name,
                  'qty': qty,
                  'price': price,
                  'total': addOn['total'] ?? 0,
                });
              }

              final bool hasAnyQr =
                  mainTicketQrs.isNotEmpty ||
                  companionQrs.isNotEmpty ||
                  addOnQrItems.isNotEmpty;

              if (hasAnyQr) {
                // ✅ FIX: Group add-ons yang sama agar tidak muncul satu-satu di struk
                final Map<String, Map<String, dynamic>> _groupedAddOns = {};
                for (final d in strucDetails) {
                  if (d['type'] != 'addon') continue;
                  final key = d['name'].toString();
                  if (_groupedAddOns.containsKey(key)) {
                    _groupedAddOns[key]!['qty'] =
                        _asInt(_groupedAddOns[key]!['qty']) + _asInt(d['qty']);
                    _groupedAddOns[key]!['total'] =
                        _asInt(_groupedAddOns[key]!['total']) +
                        _asInt(d['total']);
                  } else {
                    _groupedAddOns[key] = Map<String, dynamic>.from(d);
                  }
                }
                final finalStrucDetails = [
                  ...strucDetails.where((d) => d['type'] != 'addon'),
                  ..._groupedAddOns.values,
                ];

                await _printWithPrintNodeDirectNoState(
                  mainTicketQrs: mainTicketQrs,
                  companionQrs: companionQrs,
                  addOnQrItems: addOnQrItems,
                  eventName: capturedEventName,
                  orderId: orderId,
                  customerName: capturedCustomerName,
                  bookingDate: capturedDate,
                  scaffoldMsg: scaffoldMsg,
                  kasirName: capturedKasirName,
                  paymentMethod: capturedPaymentMethod,
                  paymentTotal: tx.grandTotal ?? capturedTotal,
                  strucDetails: finalStrucDetails, // ✅ pakai yang sudah digroup
                );
              }
            } catch (e) {
              debugPrint('[PRINT] Gagal: $e');
              scaffoldMsg.showSnackBar(
                SnackBar(
                  content: Text('Gagal print QR: $e'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }

          // Langsung keluar setelah submit (popup dihapus)
          if (navigator.canPop()) {
            navigator.pop();
          }
          scaffoldMsg.showSnackBar(
            const SnackBar(
              content: Text('Booking berhasil dibuat'),
              backgroundColor: Colors.green,
            ),
          );

          // ✅ [DIUBAH] Kirim WA — pakai nomor override kalau dicentang,
          // fallback ke nomor utama (_phoneController) kalau tidak
          try {
            if (bookingId.isNotEmpty) {
              if (capturedSendWa) {
                // Kirim ke nomor WA override
                await bookingRepo.sendWhatsappReceiptToPhone(
                  bookingId,
                  capturedWaPhone,
                );
                scaffoldMsg.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Transaksi berhasil & WhatsApp terkirim ke $capturedWaPhone',
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              } else {
                // Kirim ke nomor utama (perilaku lama)
                await bookingRepo.sendWhatsappReceipt(bookingId);
                scaffoldMsg.showSnackBar(
                  const SnackBar(
                    content: Text('Transaksi berhasil & WhatsApp terkirim'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            }
          } catch (e) {
            scaffoldMsg.showSnackBar(
              SnackBar(
                content: Text(
                  'Transaksi berhasil, tapi gagal kirim WhatsApp: $e',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }

          // Kirim Email (opsional)
          if (capturedSendEmail) {
            try {
              if (bookingId.isNotEmpty) {
                await bookingRepo.sendEmailReceipt(bookingId, capturedEmail);
                scaffoldMsg.showSnackBar(
                  SnackBar(
                    content: Text('Struk juga terkirim ke $capturedEmail'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            } catch (e) {
              scaffoldMsg.showSnackBar(
                SnackBar(
                  content: Text(
                    'Transaksi berhasil, tapi gagal kirim email: $e',
                  ),
                  backgroundColor: Colors.orange,
                ),
              );
            }
          }
        }

        if (state is BookingCashSuccess) {
          await handleStaffSuccess(state.booking);
          return;
        }

        if (state is BookingSuccess) {
          final orderId = state.booking.orderId;
          final redirectUrl = state.booking.redirectUrl;
          if (_isTunaiOrNonTunai) {
            await handleStaffSuccess(state.booking);
            return;
          }
          if (_isMidtransPayment) {
            _pendingOrderId = orderId;
            if ((redirectUrl == null || redirectUrl.isEmpty) &&
                !_payTriggered) {
              _payTriggered = true;
              context.read<BookingBloc>().add(PayBooking(orderId));
              return;
            }
            if (redirectUrl != null && redirectUrl.isNotEmpty) {
              final ok = await _openExternalSafariSafe(redirectUrl);
              if (ok && mounted) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  Navigator.of(context, rootNavigator: true).pop();
                  if (_isCustomerLogin && _pendingOrderId != null) {
                    context.read<CustomerSalesHistoryBloc>().add(
                      const LoadCustomerSalesHistory(searchQuery: null),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Pembayaran selesai. Silakan check WhatsApp untuk QR Tiket.',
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
          final ok = await _openExternalSafariSafe(url);
          if (!ok) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text("Gagal buka browser: $url"),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }
          if (!mounted) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            Navigator.of(context, rootNavigator: true).pop();
            if (_isCustomerLogin && _pendingOrderId != null) {
              context.read<CustomerSalesHistoryBloc>().add(
                const LoadCustomerSalesHistory(searchQuery: null),
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Pembayaran selesai. Silakan check WhatsApp untuk QR Tiket.',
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
                          // ── HEADER ──────────────────────────────────────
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

                          // ── BODY ─────────────────────────────────────────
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
                                  label: "Pendamping",
                                  value: _getCompanionPriceDisplay(),
                                  sizes: sizes,
                                ),

                                if (_selectedPackage != null) ...[
                                  const SizedBox(height: 4),
                                  _buildPackagePriceSummaryRow(
                                    bodyFontSize,
                                    priceFormatter,
                                  ),
                                ],

                                const Divider(height: 24),
                                _buildInfoRow(
                                  context,
                                  label: "Total Harga",
                                  value: priceFormatter.format(_totalPrice),
                                  sizes: sizes,
                                  isTotal: true,
                                ),
                                SizedBox(height: fieldGap),

                                // ── Phone + Email + WA fields (tunai/non-tunai) ──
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
                                  const SizedBox(height: 8),

                                  // ✅ [BARU] Field PIN otorisasi
                                  if (_needsOverridePin) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      margin: const EdgeInsets.only(bottom: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.red.shade50,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: Colors.red.shade200,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.lock_clock,
                                            size: 14,
                                            color: Colors.red.shade700,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'Booking di luar jam operasional. Masukkan PIN otorisasi.',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.red.shade700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextFormField(
                                      controller: _overridePinController,
                                      decoration: const InputDecoration(
                                        labelText: "PIN Otorisasi",
                                        hintText:
                                            "Dari admin/superadmin/finance",
                                        border: OutlineInputBorder(),
                                        prefixIcon: Icon(Icons.lock_outline),
                                      ),
                                      keyboardType: TextInputType.number,
                                      obscureText: true,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _submitByEnter(),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                    ),
                                    SizedBox(height: fieldGap),
                                  ],

                                  if (_sendWaReceipt) ...[
                                    const SizedBox(height: 4),
                                    TextFormField(
                                      controller: _waController,
                                      decoration: const InputDecoration(
                                        labelText: "No. WhatsApp",
                                        hintText: "Contoh: 08xxxx / 628xxxx",
                                        border: OutlineInputBorder(),
                                        prefixIcon: Icon(Icons.chat),
                                      ),
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.next,
                                      validator: _validateWaOverride,
                                      onFieldSubmitted: (_) => _submitByEnter(),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9+ ]'),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: fieldGap),
                                  ],

                                  // Checkbox kirim Email
                                  CheckboxListTile(
                                    value: _sendEmailReceipt,
                                    onChanged: (v) {
                                      setState(
                                        () => _sendEmailReceipt = v ?? false,
                                      );
                                    },
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: Text(
                                      'Kirim via Email',
                                      style: TextStyle(fontSize: bodyFontSize),
                                    ),
                                  ),
                                  if (_sendEmailReceipt) ...[
                                    const SizedBox(height: 4),
                                    TextFormField(
                                      controller: _emailController,
                                      decoration: const InputDecoration(
                                        labelText: "Email",
                                        hintText: "contoh: nama@email.com",
                                        border: OutlineInputBorder(),
                                        prefixIcon: Icon(Icons.email_outlined),
                                      ),
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      validator: _validateEmail,
                                      onFieldSubmitted: (_) => _submitByEnter(),
                                    ),
                                    SizedBox(height: fieldGap),
                                  ],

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
                                            device == DeviceSize.mobileSmall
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

                                // Quantity counters
                                _buildCounterField(
                                  context,
                                  label: "Jumlah Tiket",
                                  value: _ticketQuantity,
                                  min: 0,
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

                                if (_companionQuantity > 0 &&
                                    widget.event.freeCompanion != true) ...[
                                  const SizedBox(height: 8),
                                  _buildCompanionBreakdown(bodyFontSize),
                                ],

                                if (_isTunaiOrNonTunai) ...[
                                  SizedBox(height: fieldGap),
                                  _buildPackagesSection(
                                    context,
                                    sizes,
                                    priceFormatter,
                                  ),
                                ],

                                if (_isTunaiOrNonTunai &&
                                    _selectedPackage == null) ...[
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

                          // ── FOOTER ───────────────────────────────────────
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
                                            device == DeviceSize.mobileSmall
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
                                          _isPrinting ||
                                          _isSubmitting;
                                      return ElevatedButton(
                                        onPressed: (isLoading || !_canSubmit)
                                            ? null
                                            : _submitBooking,
                                        style: ElevatedButton.styleFrom(
                                          padding: EdgeInsets.symmetric(
                                            vertical:
                                                device == DeviceSize.mobileSmall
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

  // =========================================================
  // PACKAGES SECTION WIDGET
  // =========================================================

  Widget _buildPackagesSection(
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

    if (_loadingPackages) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.purple.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.purple.shade200),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.purple.shade400,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Memuat paketan...',
              style: TextStyle(
                fontSize: bodyFontSize,
                color: Colors.purple.shade700,
              ),
            ),
          ],
        ),
      );
    }

    if (_packages.isEmpty) return const SizedBox.shrink();

    final fmt = priceFormatter;
    final priceMap = _addOnPriceMap;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.purple.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.purple.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_offer, color: Colors.purple.shade700, size: 20),
              const SizedBox(width: 8),
              Text(
                'Paket Bundling (Opsional)',
                style: TextStyle(
                  fontSize: bodyFontSize + 1,
                  fontWeight: FontWeight.w600,
                  color: Colors.purple.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Pilih paket untuk mendapatkan diskon add-ons. Hanya 1 paket per transaksi.',
            style: TextStyle(
              fontSize: bodyFontSize - 1,
              color: Colors.purple.shade600,
            ),
          ),
          const SizedBox(height: 10),

          ..._packages.map((pkg) {
            final isSelected = _selectedPackageId == pkg.id;
            final normalTotal = pkg.computeAddOnsTotal(priceMap);
            final finalPrice = pkg.computeFinalAddOnsPrice(priceMap);
            final savings = pkg.computeSavings(priceMap);

            final itemNames = pkg.items
                .map((it) {
                  final qty = it.quantity > 1 ? ' ×${it.quantity}' : '';
                  return '${it.addOnName}$qty';
                })
                .join(', ');

            String pricingLabel;
            if (pkg.pricingMode == PackagePricingMode.manual) {
              pricingLabel = fmt.format(finalPrice);
            } else {
              final pct = pkg.discountPercent ?? 0;
              final pctStr = pct.truncateToDouble() == pct
                  ? pct.toInt().toString()
                  : pct.toStringAsFixed(1);
              pricingLabel = 'Diskon $pctStr% → ${fmt.format(finalPrice)}';
            }

            return GestureDetector(
              onTap: () => _selectPackage(pkg.id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.purple.shade100 : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected
                        ? Colors.purple.shade500
                        : Colors.purple.shade200,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? Colors.purple.shade600
                            : Colors.transparent,
                        border: Border.all(
                          color: isSelected
                              ? Colors.purple.shade600
                              : Colors.grey.shade400,
                          width: 2,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              size: 12,
                              color: Colors.white,
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  pkg.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: bodyFontSize,
                                    color: isSelected
                                        ? Colors.purple.shade800
                                        : Colors.grey.shade900,
                                  ),
                                ),
                              ),
                              if (savings > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.purple.shade200
                                        : Colors.purple.shade50,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'Hemat ${fmt.format(savings)}',
                                    style: TextStyle(
                                      fontSize: bodyFontSize - 2,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.purple.shade700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (pkg.description != null &&
                              pkg.description!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              pkg.description!,
                              style: TextStyle(
                                fontSize: bodyFontSize - 2,
                                color: Colors.grey.shade600,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            'Isi: $itemNames',
                            style: TextStyle(
                              fontSize: bodyFontSize - 1,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              if (normalTotal != finalPrice) ...[
                                Text(
                                  fmt.format(normalTotal),
                                  style: TextStyle(
                                    fontSize: bodyFontSize - 2,
                                    color: Colors.grey.shade500,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                pricingLabel,
                                style: TextStyle(
                                  fontSize: bodyFontSize - 1,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.purple.shade700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          if (_selectedPackageId != null) ...[
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => _selectPackage(null),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.close, size: 14, color: Colors.purple.shade600),
                  const SizedBox(width: 4),
                  Text(
                    'Batal pilih paket (pilih add-ons individual)',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.purple.shade600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPackagePriceSummaryRow(double bodyFontSize, NumberFormat fmt) {
    final pkg = _selectedPackage!;
    final priceMap = _addOnPriceMap;
    final finalPrice = pkg.computeFinalAddOnsPrice(priceMap);
    final savings = pkg.computeSavings(priceMap);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.purple.shade50,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(Icons.local_offer, size: 14, color: Colors.purple.shade600),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Paket: ${pkg.name}',
              style: TextStyle(
                fontSize: bodyFontSize - 1,
                color: Colors.purple.shade800,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                fmt.format(finalPrice),
                style: TextStyle(
                  fontSize: bodyFontSize - 1,
                  color: Colors.purple.shade700,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (savings > 0)
                Text(
                  'hemat ${fmt.format(savings)}',
                  style: TextStyle(
                    fontSize: bodyFontSize - 3,
                    color: Colors.green.shade600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompanionBreakdown(double bodyFontSize) {
    final unitPrice = _companionUnitPrice(_selectedDate);

    if (widget.event.freeCompanion == true) {
      final freeCount = _ticketQuantity.clamp(0, _companionQuantity);
      final paidCount = (_companionQuantity - freeCount).clamp(
        0,
        _companionQuantity,
      );

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.green.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 14,
                  color: Colors.green.shade700,
                ),
                const SizedBox(width: 6),
                Text(
                  'Rincian Pendamping',
                  style: TextStyle(
                    fontSize: bodyFontSize - 1,
                    fontWeight: FontWeight.w600,
                    color: Colors.green.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$freeCount pendamping gratis (1 gratis per tiket utama)',
              style: TextStyle(
                fontSize: bodyFontSize - 1,
                color: Colors.green.shade700,
              ),
            ),
            if (paidCount > 0)
              Text(
                '$paidCount pendamping bayar × ${_formatCurrency(unitPrice)} = ${_formatCurrency(paidCount * unitPrice)}',
                style: TextStyle(
                  fontSize: bodyFontSize - 1,
                  color: Colors.orange.shade800,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                Icon(
                  Icons.info_outline,
                  size: 14,
                  color: Colors.orange.shade700,
                ),
                const SizedBox(width: 6),
                Text(
                  'Rincian Pendamping',
                  style: TextStyle(
                    fontSize: bodyFontSize - 1,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$_companionQuantity pendamping berbayar × ${_formatCurrency(unitPrice)} = ${_formatCurrency(_companionQuantity * unitPrice)}',
              style: TextStyle(
                fontSize: bodyFontSize - 1,
                color: Colors.orange.shade800,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
  }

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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: bodyFontSize,
                fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
                color: Colors.grey.shade800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: bodyFontSize,
                fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
                color: isTotal ? Colors.orange.shade800 : Colors.grey.shade900,
              ),
            ),
          ),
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
    final isWeekend = _isPremiumDay(_selectedDate);
    final schedule = _activeScheduleFor(_selectedDate);
    final isPremium = isWeekend || schedule != null;

    return Column(
      children: [
        InkWell(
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isPremium
                          ? Colors.orange.shade100
                          : Colors.green.shade100,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      schedule != null
                          ? 'Harga Spesial'
                          : (_isPremiumDay(_selectedDate)
                                ? 'Weekend/Libur'
                                : 'Weekday'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isPremium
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
        ),

        if (schedule != null)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.shade300),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.celebration,
                  size: 16,
                  color: Colors.orange.shade700,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '🎉 Harga spesial: ${schedule.name} berlaku '
                    '${DateFormat('d MMM', 'id_ID').format(schedule.startDate)} – '
                    '${DateFormat('d MMM yyyy', 'id_ID').format(schedule.endDate)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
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
                fontSize: bodyFontSize + 2,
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
                onChanged(_clampInt(v, min: min, max: max));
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
          vertical: device == DeviceSize.mobileSmall ? 10 : 14,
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

    final addOnTotal = _calcIndividualAddOnTotal();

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
                'Add-Ons Individual (Opsional)',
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
                        const SizedBox(height: 2),
                        Builder(
                          builder: (context) {
                            final printQr = a.printQr;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: printQr
                                    ? Colors.green.shade100
                                    : Colors.orange.shade100,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: printQr
                                      ? Colors.green.shade300
                                      : Colors.orange.shade300,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    printQr ? Icons.qr_code : Icons.receipt,
                                    size: 12,
                                    color: printQr
                                        ? Colors.green.shade700
                                        : Colors.orange.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    printQr ? 'Cetak QR' : 'Invoice Only',
                                    style: TextStyle(
                                      fontSize: bodyFontSize - 2,
                                      color: printQr
                                          ? Colors.green.shade800
                                          : Colors.orange.shade800,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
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

extension _Let<T> on T {}
