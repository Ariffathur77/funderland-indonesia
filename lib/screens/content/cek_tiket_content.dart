import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

// ─────────────────────────────────────────────────────────────
// MODEL
// ─────────────────────────────────────────────────────────────
class _SearchResult {
  final String id;
  final String orderId;
  final String customerPhone;
  final String customerName;
  final String paymentStatus;
  final String paymentStatusText;
  final String eventName;
  final int ticketQuantity;
  final double grandTotal;
  final String? createdAt;

  _SearchResult({
    required this.id,
    required this.orderId,
    required this.customerPhone,
    required this.customerName,
    required this.paymentStatus,
    required this.paymentStatusText,
    required this.eventName,
    required this.ticketQuantity,
    required this.grandTotal,
    this.createdAt,
  });

  factory _SearchResult.fromJson(Map<String, dynamic> j) => _SearchResult(
    id: j['id'] ?? '',
    orderId: j['order_id'] ?? '',
    customerPhone: j['customer_phone'] ?? '',
    customerName: j['customer_name'] ?? '-',
    paymentStatus: j['payment_status'] ?? '',
    paymentStatusText: j['payment_status_text'] ?? '',
    eventName: j['event_name'] ?? '-',
    ticketQuantity: j['ticket_quantity'] ?? 0,
    grandTotal: (j['grand_total'] ?? 0).toDouble(),
    createdAt: j['created_at'],
  );
}

class _TicketDetail {
  final int id;
  final String qrCode;
  final String status;
  final String? usedAt;
  final String ticketType;
  final int? usedDeviceId;
  final String? usedDeviceName;

  _TicketDetail({
    required this.id,
    required this.qrCode,
    required this.status,
    this.usedAt,
    required this.ticketType,
    this.usedDeviceId,
    this.usedDeviceName,
  });

  factory _TicketDetail.fromJson(Map<String, dynamic> j) => _TicketDetail(
    id: j['id'],
    qrCode: j['qr_code'] ?? '',
    status: j['status'] ?? 'available',
    usedAt: j['used_at'],
    ticketType: j['ticket_type'] ?? 'REGULAR',
    usedDeviceId: j['used_device_id'],
    usedDeviceName: j['used_device_name'],
  );
}

class _BookingDetail {
  final String eventName;
  final int qty;
  final int companionQty;
  final double priceAtTransaction;
  final double companionPriceAtTransaction;
  final double total;
  final List<_TicketDetail> tickets;

  _BookingDetail({
    required this.eventName,
    required this.qty,
    required this.companionQty,
    required this.priceAtTransaction,
    required this.companionPriceAtTransaction,
    required this.total,
    required this.tickets,
  });

  factory _BookingDetail.fromJson(Map<String, dynamic> j) {
    final se = j['sale_event'] ?? {};
    return _BookingDetail(
      eventName: se['name'] ?? '-',
      qty: j['qty'] ?? 0,
      companionQty: j['companion_qty'] ?? 0,
      priceAtTransaction: (j['price_at_transaction'] ?? 0).toDouble(),
      companionPriceAtTransaction: (j['companion_price_at_transaction'] ?? 0)
          .toDouble(),
      total: (j['total'] ?? 0).toDouble(),
      tickets: (j['tickets'] as List<dynamic>? ?? [])
          .map((t) => _TicketDetail.fromJson(t))
          .toList(),
    );
  }
}

class _AddOn {
  final int id;
  final String name;
  final double basePrice;
  final bool printQr;
  final int qty;
  final double priceAtTransaction;
  final double total;
  final String? qrCode;
  final String status;
  final String? usedAt;
  final String? usedDeviceName;

  _AddOn({
    required this.id,
    required this.name,
    required this.basePrice,
    required this.printQr,
    required this.qty,
    required this.priceAtTransaction,
    required this.total,
    this.qrCode,
    required this.status,
    this.usedAt,
    this.usedDeviceName,
  });

  factory _AddOn.fromJson(Map<String, dynamic> j) => _AddOn(
    id: j['id'] ?? 0,
    name: j['name'] ?? '-',
    basePrice: (j['base_price'] ?? 0).toDouble(),
    printQr: j['print_qr'] ?? false,
    qty: j['qty'] ?? 1,
    priceAtTransaction: (j['price_at_transaction'] ?? 0).toDouble(),
    total: (j['total'] ?? 0).toDouble(),
    qrCode: j['qr_code'],
    status: j['status'] ?? 'available',
    usedAt: j['used_at'],
    usedDeviceName: j['used_device_name'],
  );
}

class _BookingData {
  final String bookingId;
  final String orderId;
  final String transactionDate;
  final String? deviceName;
  final String cashierName;
  final String? checkinAt;
  final String? checkinCashierName;
  final String customerName;
  final String customerPhone;
  final double grandTotal;
  final String paymentStatus;
  final String paymentStatusText;
  final String paymentMethod;
  final List<_BookingDetail> details;
  final List<_AddOn> addOns;
  final double addOnTotal;

  _BookingData({
    required this.bookingId,
    required this.orderId,
    required this.transactionDate,
    this.deviceName,
    required this.cashierName,
    this.checkinAt,
    this.checkinCashierName,
    required this.customerName,
    required this.customerPhone,
    required this.grandTotal,
    required this.paymentStatus,
    required this.paymentStatusText,
    required this.paymentMethod,
    required this.details,
    required this.addOns,
    required this.addOnTotal,
  });

  factory _BookingData.fromJson(Map<String, dynamic> j) => _BookingData(
    bookingId: j['id'] ?? '',
    orderId: j['order_id'] ?? '',
    transactionDate: j['transaction_date'] ?? '',
    deviceName: j['device_name'],
    cashierName: j['cashier_name'] ?? '-',
    checkinAt: j['checkin_at'],
    checkinCashierName: j['checkin_cashier_name'],
    customerName: j['customer_name'] ?? '-',
    customerPhone: j['customer_phone'] ?? '-',
    grandTotal: (j['grand_total'] ?? 0).toDouble(),
    paymentStatus: j['payment_status'] ?? '',
    paymentStatusText: j['payment_status_text'] ?? '',
    paymentMethod: j['payment_method'] ?? '-',
    details: (j['details'] as List<dynamic>? ?? [])
        .map((d) => _BookingDetail.fromJson(d))
        .toList(),
    addOnTotal: (j['add_on_total'] ?? 0).toDouble(),
    addOns: (j['add_ons'] as List<dynamic>? ?? [])
        .map((a) => _AddOn.fromJson(a))
        .toList(),
  );

  List<_TicketDetail> get allTickets =>
      details.expand((d) => d.tickets).toList();

  int get totalTickets => allTickets.length;
  int get usedTickets => allTickets.where((t) => t.status == 'used').length;
  int get availableTickets =>
      allTickets.where((t) => t.status == 'available').length;
}

// ─────────────────────────────────────────────────────────────
// SCREEN
// ─────────────────────────────────────────────────────────────
class CekTiketContent extends StatefulWidget {
  const CekTiketContent({super.key});

  @override
  State<CekTiketContent> createState() => _CekTiketContentState();
}

class _CekTiketContentState extends State<CekTiketContent> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  Timer? _debounce;

  Map<int, String> _deviceMap = {};

  // Search suggestion state
  bool _searching = false;
  List<_SearchResult> _suggestions = [];
  bool _showSuggestions = false;

  // Detail state
  bool _loadingDetail = false;
  String? _error;
  _BookingData? _data;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(_onInputChanged);
    _fetchDevices();
  }

  String? _getToken() {
    final state = context.read<AuthBloc>().state;
    if (state is AuthAuthenticated) return state.token;
    return null;
  }

  // ── Debounce input → auto search suggestion ────────────────
  void _onInputChanged() {
    final text = _searchCtrl.text.trim();
    setState(() {
      // Reset detail kalau user ngedit lagi
      if (_data != null || _error != null) {
        _data = null;
        _error = null;
      }
      if (text.length < 3) {
        _suggestions = [];
        _showSuggestions = false;
      }
    });

    if (text.length < 3) return;

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _fetchSuggestions(text);
    });
  }

  Future<void> _fetchSuggestions(String q) async {
    final token = _getToken();
    if (token == null) return;

    setState(() => _searching = true);

    try {
      final uri = Uri.parse(
        'https://funderlandindonesia.com/api/v1/transactions/search?q=${Uri.encodeComponent(q)}',
      );
      final res = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['success'] == true) {
          final list = (json['data']['results'] as List? ?? [])
              .map((e) => _SearchResult.fromJson(e))
              .toList();
          setState(() {
            _suggestions = list;
            _showSuggestions = list.isNotEmpty;
          });
        }
      }
    } catch (_) {
      // silent fail — biarkan user tetap bisa ketik manual
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _fetchDevices() async {
    final token = _getToken();
    if (token == null) return;
    try {
      final res = await http
          .get(
            Uri.parse('https://funderlandindonesia.com/api/v1/devices'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['success'] == true && json['data'] is List) {
          final map = <int, String>{};
          for (final d in json['data']) {
            map[d['id']] = d['name'] ?? '-';
          }
          if (mounted) setState(() => _deviceMap = map);
        }
      }
    } catch (_) {}
  }

  // ── Pilih suggestion → langsung load detail ────────────────
  Future<void> _selectSuggestion(_SearchResult s) async {
    _focusNode.unfocus();
    setState(() {
      _showSuggestions = false;
      _suggestions = [];
      // Tampilkan order_id di field (tanpa prefix FN-ORDER-)
      final display = s.orderId.startsWith('FN-ORDER-')
          ? s.orderId.substring('FN-ORDER-'.length)
          : s.orderId;
      _searchCtrl.text = display;
      _searchCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _searchCtrl.text.length),
      );
    });
    await _loadDetail(s.id); // pakai id "booking-123" langsung
  }

  // ── Load detail by sales_id ────────────────────────────────
  Future<void> _loadDetail(String salesId) async {
    final token = _getToken();
    if (token == null) {
      setState(() => _error = 'Sesi login tidak valid. Silakan login ulang.');
      return;
    }

    setState(() {
      _loadingDetail = true;
      _error = null;
      _data = null;
    });

    try {
      final uri = Uri.parse(
        'https://funderlandindonesia.com/api/v1/transactions/detail/${Uri.encodeComponent(salesId)}',
      );
      final res = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['success'] == true && json['data'] != null) {
          setState(() => _data = _BookingData.fromJson(json['data']));
        } else {
          setState(() => _error = json['message'] ?? 'Order tidak ditemukan.');
        }
      } else if (res.statusCode == 404) {
        setState(() => _error = 'Order tidak ditemukan.');
      } else if (res.statusCode == 403) {
        setState(() => _error = 'Akses ditolak.');
      } else {
        setState(() => _error = 'Terjadi kesalahan (${res.statusCode}).');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Gagal terhubung ke server.');
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  // ── Search manual (tombol Cari / enter) ───────────────────
  Future<void> _searchManual() async {
    _focusNode.unfocus();
    final input = _searchCtrl.text.trim();
    if (input.isEmpty) return;

    setState(() => _showSuggestions = false);

    // Wrap jadi FN-ORDER-... lalu hit detail endpoint
    final upper = input.toUpperCase();
    final salesId = upper.startsWith('FN-ORDER-') ? upper : 'FN-ORDER-$upper';
    await _loadDetail(salesId);
  }

  // ── FORMAT helpers (sama seperti sebelumnya) ──────────────
  String _formatDate(String iso) {
    try {
      return DateFormat(
        'dd MMM yyyy, HH:mm',
        'id_ID',
      ).format(DateTime.parse(iso).toLocal());
    } catch (_) {
      return iso;
    }
  }

  String _formatCurrency(double v) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(v);

  Color _statusColor(String s) => switch (s.toLowerCase()) {
    'available' => const Color(0xFF22C55E),
    'used' => const Color(0xFF6B7280),
    'expired' => const Color(0xFFEF4444),
    _ => const Color(0xFFF59E0B),
  };

  String _statusLabel(String s) => switch (s.toLowerCase()) {
    'available' => 'Valid',
    'used' => 'Sudah Digunakan',
    'expired' => 'Kedaluwarsa',
    _ => s,
  };

  IconData _statusIcon(String s) => switch (s.toLowerCase()) {
    'available' => Icons.check_circle_rounded,
    'used' => Icons.cancel_rounded,
    'expired' => Icons.timer_off_rounded,
    _ => Icons.help_rounded,
  };

  // ── BUILD ──────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: GestureDetector(
              // tap di luar → tutup suggestion
              onTap: () => setState(() => _showSuggestions = false),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSearchBar(),
                    const SizedBox(height: 20),
                    if (_loadingDetail) _buildLoading(),
                    if (_error != null) _buildError(),
                    if (_data != null) ...[
                      _buildOrderSummary(_data!),
                      const SizedBox(height: 16),
                      _buildTicketStats(_data!),
                      const SizedBox(height: 16),
                      if (_data!.addOns.isNotEmpty) ...[
                        _buildAddOnsSection(_data!),
                        const SizedBox(height: 16),
                      ],
                      ..._data!.details.map(_buildDetailSection),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.qr_code_scanner_rounded,
              color: Colors.orange.shade700,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Cek Tiket',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87,
                ),
              ),
              Text(
                'Cari by order ID atau no. HP',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Cari Order',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Ketik kode unik FN-ORDER-',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      focusNode: _focusNode,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _searchManual(),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: '9B157EA1',
                        hintStyle: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                        ),
                        prefixIcon: _searching
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.orange,
                                  ),
                                ),
                              )
                            : Icon(Icons.search, color: Colors.grey.shade400),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.close,
                                  size: 18,
                                  color: Colors.grey.shade400,
                                ),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {
                                    _data = null;
                                    _error = null;
                                    _suggestions = [];
                                    _showSuggestions = false;
                                  });
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.orange.shade400,
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _loadingDetail ? null : _searchManual,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange.shade600,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _loadingDetail
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Cari',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // ── Suggestion dropdown ────────────────────────────
        if (_showSuggestions && _suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: _suggestions.map((s) {
                final isPaid =
                    s.paymentStatus == 'paid' ||
                    s.paymentStatus == 'settlement';
                return InkWell(
                  onTap: () => _selectSuggestion(s),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isPaid
                                ? Colors.green.shade50
                                : Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isPaid
                                ? Icons.check_circle_rounded
                                : Icons.pending_rounded,
                            color: isPaid
                                ? Colors.green.shade600
                                : Colors.orange.shade600,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.orderId.startsWith('FN-ORDER-')
                                    ? s.orderId.substring(9)
                                    : s.orderId,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87,
                                ),
                              ),
                              Text(
                                '${s.customerName} · ${s.customerPhone}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                              Text(
                                '${s.eventName} · ${s.ticketQuantity} tiket',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isPaid
                                    ? Colors.green.shade50
                                    : Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                s.paymentStatusText,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isPaid
                                      ? Colors.green.shade700
                                      : Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(40),
        child: CircularProgressIndicator(color: Colors.orange),
      ),
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade400),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _error!,
              style: TextStyle(
                color: Colors.red.shade700,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSummary(_BookingData d) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Header order ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade500, Colors.orange.shade700],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    d.orderId,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                // Payment status badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(0.4)),
                  ),
                  child: Text(
                    d.paymentStatusText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Info rows ──
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (d.deviceName != null && d.deviceName!.isNotEmpty)
                  _infoRow(Icons.devices_rounded, 'Nama Device', d.deviceName!),
                _infoRow(Icons.person_rounded, 'Pelanggan', d.customerName),
                _infoRow(Icons.phone_rounded, 'No. HP', d.customerPhone),
                _infoRow(
                  Icons.calendar_today_rounded,
                  'Tanggal Transaksi',
                  _formatDate(d.transactionDate),
                ),
                _infoRow(Icons.badge_rounded, 'Kasir', d.cashierName),
                _infoRow(
                  Icons.payment_rounded,
                  'Metode Bayar',
                  d.paymentMethod,
                ),
                if (d.checkinAt != null)
                  _infoRow(
                    Icons.login_rounded,
                    'Check-in',
                    _formatDate(d.checkinAt!),
                  ),
                if (d.checkinCashierName != null)
                  _infoRow(
                    Icons.manage_accounts_rounded,
                    'Petugas Check-in',
                    d.checkinCashierName!,
                  ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Grand Total',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      _formatCurrency(d.grandTotal),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade400),
          const SizedBox(width: 10),
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketStats(_BookingData d) {
    return Row(
      children: [
        _statCard(
          'Total Tiket',
          d.totalTickets.toString(),
          Icons.confirmation_num_rounded,
          Colors.blue.shade400,
        ),
        const SizedBox(width: 10),
        _statCard(
          'Valid',
          d.availableTickets.toString(),
          Icons.check_circle_rounded,
          Colors.green.shade400,
        ),
        const SizedBox(width: 10),
        _statCard(
          'Digunakan',
          d.usedTickets.toString(),
          Icons.cancel_rounded,
          Colors.grey.shade400,
        ),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailSection(_BookingDetail detail) {
    final regularTickets = detail.tickets
        .where((t) => t.ticketType == 'REGULAR')
        .toList();
    final companionTickets = detail.tickets
        .where((t) => t.ticketType == 'COMPANION')
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Event header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              border: Border(bottom: BorderSide(color: Colors.orange.shade100)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.event_rounded,
                  color: Colors.orange.shade600,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    detail.eventName,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Colors.orange.shade800,
                    ),
                  ),
                ),
                Text(
                  '${detail.qty} tiket + ${detail.companionQty} pendamping',
                  style: TextStyle(fontSize: 12, color: Colors.orange.shade600),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Harga info
                Row(
                  children: [
                    _priceChip(
                      'Regular',
                      _formatCurrency(detail.priceAtTransaction),
                    ),
                    const SizedBox(width: 8),
                    _priceChip(
                      'Pendamping',
                      _formatCurrency(detail.companionPriceAtTransaction),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (regularTickets.isNotEmpty) ...[
                  _ticketTypeHeader('REGULAR', regularTickets.length),
                  const SizedBox(height: 8),
                  ...regularTickets.map((t) => _buildTicketCard(t)),
                ],
                if (companionTickets.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _ticketTypeHeader('PENDAMPING', companionTickets.length),
                  const SizedBox(height: 8),
                  ...companionTickets.map((t) => _buildTicketCard(t)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceChip(String label, String price) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
            TextSpan(
              text: price,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.black87,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ticketTypeHeader(String label, int count) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: label == 'REGULAR'
                ? Colors.blue.shade50
                : Colors.purple.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: label == 'REGULAR'
                  ? Colors.blue.shade700
                  : Colors.purple.shade700,
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$count tiket',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade500,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildTicketCard(_TicketDetail ticket) {
    final statusColor = _statusColor(ticket.status);
    final statusLabel = _statusLabel(ticket.status);
    final statusIcon = _statusIcon(ticket.status);

    // Nama device terdaftar di sistem (mis. "Trial Device") dari used_device_id
    final registeredDeviceName = ticket.usedDeviceId != null
        ? _deviceMap[ticket.usedDeviceId!]
        : null;

    // Nama HP gate keeper yang melakukan scan (kalau scan via app gate keeper)
    final scannerDeviceName = ticket.usedDeviceName;

    // Gabungkan untuk tampilan
    String? deviceLabel;
    if (registeredDeviceName != null && registeredDeviceName.isNotEmpty) {
      if (scannerDeviceName != null && scannerDeviceName.isNotEmpty) {
        deviceLabel = '$registeredDeviceName · $scannerDeviceName';
      } else {
        deviceLabel = registeredDeviceName;
      }
    } else if (scannerDeviceName != null && scannerDeviceName.isNotEmpty) {
      deviceLabel = scannerDeviceName;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.qr_code_rounded, color: statusColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ticket.qrCode,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                if (ticket.usedAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Digunakan: ${_formatDate(ticket.usedAt!)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ),
                // ← TAMBAH: nama device
                if (deviceLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        Icon(
                          Icons.devices_rounded,
                          size: 11,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            deviceLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(statusIcon, size: 12, color: statusColor),
                const SizedBox(width: 4),
                Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddOnsSection(_BookingData d) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.purple.shade50,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              border: Border(bottom: BorderSide(color: Colors.purple.shade100)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.extension_rounded,
                  color: Colors.purple.shade600,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Add-Ons',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Colors.purple.shade800,
                    ),
                  ),
                ),
                Text(
                  _formatCurrency(d.addOnTotal),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.purple.shade700,
                  ),
                ),
              ],
            ),
          ),

          // List add-on cards
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: d.addOns.map(_buildAddOnCard).toList()),
          ),
        ],
      ),
    );
  }

  Widget _buildAddOnCard(_AddOn addon) {
    final statusColor = _statusColor(addon.status);
    final statusLabel = _statusLabel(addon.status);
    final statusIcon = _statusIcon(addon.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.extension_rounded,
                  color: Colors.purple.shade400,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      addon.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      '${addon.qty}x  ${_formatCurrency(addon.priceAtTransaction)}  =  ${_formatCurrency(addon.total)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    if (addon.usedAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Digunakan: ${_formatDate(addon.usedAt!)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ),
                    if (addon.usedDeviceName != null &&
                        addon.usedDeviceName!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Icon(
                              Icons.devices_rounded,
                              size: 11,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              addon.usedDeviceName!,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 12, color: statusColor),
                    const SizedBox(width: 4),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // QR code row — hanya tampil kalau print_qr: true
          if (addon.printQr && addon.qrCode != null && addon.qrCode!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  const SizedBox(width: 50), // align dengan teks di atas
                  Icon(
                    Icons.qr_code_rounded,
                    size: 14,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    addon.qrCode!,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }
}
