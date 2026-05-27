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
class _TicketDetail {
  final int id;
  final String qrCode;
  final String status;
  final String? usedAt;
  final String ticketType;
  final int? usedDeviceId;

  _TicketDetail({
    required this.id,
    required this.qrCode,
    required this.status,
    this.usedAt,
    required this.ticketType,
    this.usedDeviceId,
  });

  factory _TicketDetail.fromJson(Map<String, dynamic> j) => _TicketDetail(
    id: j['id'],
    qrCode: j['qr_code'] ?? '',
    status: j['status'] ?? 'available',
    usedAt: j['used_at'],
    ticketType: j['ticket_type'] ?? 'REGULAR',
    usedDeviceId: j['used_device_id'],
  );
}

class _DeviceInfo {
  final int id;
  final String name;

  _DeviceInfo({required this.id, required this.name});

  factory _DeviceInfo.fromJson(Map<String, dynamic> j) =>
      _DeviceInfo(id: j['id'], name: j['name'] ?? '-');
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
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();
  Map<int, String> _deviceMap = {}; // id → name

  bool _loading = false;
  String? _error;
  _BookingData? _data;

  // ── API ────────────────────────────────────────────────────
  String? _getToken() {
    final state = context.read<AuthBloc>().state;
    if (state is AuthAuthenticated) return state.token;
    return null;
  }

  @override
  void initState() {
    super.initState();
    _fetchDevices();
  }

  Future<void> _fetchDevices() async {
    final token = _getToken();
    if (token == null) return;
    try {
      final uri = Uri.parse('https://funderlandindonesia.com/api/v1/devices');
      final response = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['success'] == true && json['data'] is List) {
          final map = <int, String>{};
          for (final d in json['data']) {
            final device = _DeviceInfo.fromJson(d);
            map[device.id] = device.name;
          }
          if (mounted) setState(() => _deviceMap = map);
        }
      }
    } catch (_) {
      // Devices gagal fetch → tidak perlu tampilkan error, nama device hanya kosong
    }
  }

  Future<void> _search() async {
    String input = _searchCtrl.text.trim();
    if (input.isEmpty) return;

    // Auto-prefix FN-ORDER- kalau belum ada
    if (!input.toUpperCase().startsWith('FN-ORDER-')) {
      input = 'FN-ORDER-$input'.toUpperCase();
    }

    final token = _getToken();
    if (token == null) {
      setState(() => _error = 'Sesi login tidak valid. Silakan login ulang.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _data = null;
    });

    try {
      // ✅ Gunakan endpoint /detail/<order_id> bukan /search?order_id=
      // Backend sudah handle FN-ORDER-xxxx di get_transaction_detail (section 2)
      final uri = Uri.parse(
        'https://funderlandindonesia.com/api/v1/transactions/detail/${Uri.encodeComponent(input)}',
      );

      final response = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['success'] == true && json['data'] != null) {
          setState(() => _data = _BookingData.fromJson(json['data']));
        } else {
          setState(() => _error = json['message'] ?? 'Order tidak ditemukan.');
        }
      } else if (response.statusCode == 404) {
        setState(() => _error = 'Order ID tidak ditemukan.');
      } else if (response.statusCode == 403) {
        setState(
          () => _error = 'Akun Anda tidak memiliki akses ke transaksi ini.',
        );
      } else {
        setState(() => _error = 'Terjadi kesalahan (${response.statusCode}).');
      }
    } catch (e) {
      setState(
        () => _error = 'Gagal terhubung ke server. Periksa koneksi Anda.',
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  // ── FORMAT ─────────────────────────────────────────────────
  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(dt);
    } catch (_) {
      return iso;
    }
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  // ── STATUS HELPERS ─────────────────────────────────────────
  Color _statusColor(String status) => switch (status.toLowerCase()) {
    'available' => const Color(0xFF22C55E),
    'used' => const Color(0xFF6B7280),
    'expired' => const Color(0xFFEF4444),
    _ => const Color(0xFFF59E0B),
  };

  String _statusLabel(String status) => switch (status.toLowerCase()) {
    'available' => 'Valid',
    'used' => 'Sudah Digunakan',
    'expired' => 'Kedaluwarsa',
    _ => status,
  };

  IconData _statusIcon(String status) => switch (status.toLowerCase()) {
    'available' => Icons.check_circle_rounded,
    'used' => Icons.cancel_rounded,
    'expired' => Icons.timer_off_rounded,
    _ => Icons.help_rounded,
  };

  // ── UI ─────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSearchBar(),
                  const SizedBox(height: 20),
                  if (_loading) _buildLoading(),
                  if (_error != null) _buildError(),
                  if (_data != null) ...[
                    _buildOrderSummary(_data!),
                    const SizedBox(height: 16),
                    _buildTicketStats(_data!),
                    const SizedBox(height: 16),
                    ..._data!.details.map((d) => _buildDetailSection(d)),
                  ],
                ],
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
                'Verifikasi tiket berdasarkan Order ID',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  focusNode: _focusNode,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Masukkan kode order (contoh: 9B157EA1CD)',
                    hintStyle: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                    ),
                    prefixIcon: Icon(Icons.search, color: Colors.grey.shade400),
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
                  onPressed: _loading ? null : _search,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade600,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _loading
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

    // ← TAMBAH: resolve nama device
    final deviceName = ticket.usedDeviceId != null
        ? _deviceMap[ticket.usedDeviceId!]
        : null;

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
                if (deviceName != null)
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
                          deviceName,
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

  @override
  void dispose() {
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }
}
