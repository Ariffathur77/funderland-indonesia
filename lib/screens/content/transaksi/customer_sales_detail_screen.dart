// lib/screens/customer/customer_sales_detail_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:timezone/timezone.dart' as tz;

class CustomerSalesDetailScreen extends StatefulWidget {
  final CustomerTransaction transaction;

  const CustomerSalesDetailScreen({super.key, required this.transaction});

  @override
  State<CustomerSalesDetailScreen> createState() =>
      _CustomerSalesDetailScreenState();
}

class _CustomerSalesDetailScreenState extends State<CustomerSalesDetailScreen> {
  late CustomerTransaction _transaction;
  bool _waSent = false;
  bool _waSending = false;

  String get _waKey {
    final oid = (_transaction.orderId ?? '').trim();
    if (oid.isNotEmpty) return 'wa_sent_order_$oid';
    return 'wa_sent_tx_${_transaction.id}';
  }

  Future<void> _loadWaSentFlag() async {
    final sp = await SharedPreferences.getInstance();
    final val = sp.getBool(_waKey) ?? false;
    if (!mounted) return;
    setState(() => _waSent = val);
  }

  Future<void> _markWaSent() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_waKey, true);
    if (!mounted) return;
    setState(() => _waSent = true);
  }

  @override
  void initState() {
    super.initState();
    _transaction = widget.transaction;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadWaSentFlag();
      _loadDetail();
    });
  }

  void _loadDetail() {
    context.read<CustomerSalesHistoryBloc>().add(
      LoadCustomerSalesDetail(salesId: _transaction.id),
    );
  }

  // =====================================================
  // HELPERS
  // =====================================================

  /// ✅ Kirim WhatsApp via backend API
  Future<void> _sendTicketsViaServer() async {
    debugPrint('[WA] _sendTicketsViaServer() called');

    if (_waSent || _waSending) {
      debugPrint('[WA] early return: _waSent=$_waSent _waSending=$_waSending');
      return;
    }

    // Show immediate feedback that button was clicked
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('📤 Mengirim ke WhatsApp...'),
          duration: Duration(seconds: 1),
        ),
      );
    }

    setState(() => _waSending = true);
    debugPrint('[WA] state updated, calling WhatsApp API...');

    try {
      final api = context.read<ApiClient>();

      // ✅ Call API endpoint untuk kirim WhatsApp
      final url = '/customer/transactions/${_transaction.id}/send-whatsapp';

      final payload = {"only_once": true};

      final response = await api.post(url, body: payload);

      debugPrint('[WA] API response: $response');

      if (!mounted) return;

      // Check response success
      final success = response['success'] ?? response['status'] == true;

      if (success) {
        await _markWaSent();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Tiket berhasil dikirim ke WhatsApp kamu'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        final message =
            response['message'] ?? response['error'] ?? 'Gagal mengirim';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Gagal kirim WA: $message'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint('[WA] ERROR: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _waSending = false);
    }
  }

  DateTime _toJakartaTime(DateTime dt) {
    final jakarta = tz.getLocation('Asia/Jakarta');
    return tz.TZDateTime.from(dt, jakarta);
  }

  String _fmtJakarta(DateTime dt) {
    final dateFmt = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');
    return dateFmt.format(_toJakartaTime(dt));
  }

  // ✅ helper anti-null string
  String _s(dynamic v, {String fallback = ''}) {
    final s = (v ?? '').toString().trim();
    if (s.isEmpty) return fallback;
    final low = s.toLowerCase();
    if (low == 'null' || low == '-' || low == 'n/a' || low == 'na') return '';
    return s;
  }

  // payment status
  String normalizeStatus(String s) {
    final v = s.toLowerCase().trim();
    if (['paid', 'lunas', 'sudah bayar', 'success', 'berhasil'].contains(v)) {
      return 'Sudah Bayar';
    }
    if (['pending', 'diproses', 'processing', 'menunggu'].contains(v)) {
      return 'Pending';
    }
    if (['failed', 'gagal', 'batal', 'cancelled', 'ditolak'].contains(v)) {
      return 'Gagal';
    }
    if (['expired', 'kadaluarsa'].contains(v)) {
      return 'Kadaluarsa';
    }
    return 'Tidak Diketahui';
  }

  Color statusBg(String s) {
    switch (normalizeStatus(s)) {
      case 'Sudah Bayar':
        return Colors.green.shade100;
      case 'Pending':
        return Colors.orange.shade100;
      case 'Gagal':
        return Colors.red.shade100;
      case 'Kadaluarsa':
        return Colors.purple.shade100;
      default:
        return Colors.grey.shade200;
    }
  }

  Color statusText(String s) {
    switch (normalizeStatus(s)) {
      case 'Sudah Bayar':
        return Colors.green.shade800;
      case 'Pending':
        return Colors.orange.shade800;
      case 'Gagal':
        return Colors.red.shade800;
      case 'Kadaluarsa':
        return Colors.purple.shade800;
      default:
        return Colors.grey.shade800;
    }
  }

  bool _isPaid(String s) => normalizeStatus(s) == 'Sudah Bayar';

  // ✅ Gate utama: QR hanya boleh tampil kalau PAID
  bool _canShowTickets(CustomerTransaction t) {
    if (!_isPaid(t.paymentStatus)) return false;
    return t.allTickets.isNotEmpty;
  }

  // ticket status
  String normalizeTicketStatus(String s) {
    final v = s.toLowerCase().trim();
    if (v == 'available') return 'Available';
    if (v == 'used') return 'Used';
    if (v == 'expired') return 'Expired';
    return 'Unknown';
  }

  Color ticketStatusBg(String s) {
    switch (normalizeTicketStatus(s)) {
      case 'Available':
        return Colors.green.shade100;
      case 'Used':
        return Colors.blue.shade100;
      case 'Expired':
        return Colors.red.shade100;
      default:
        return Colors.grey.shade200;
    }
  }

  Color ticketStatusText(String s) {
    switch (normalizeTicketStatus(s)) {
      case 'Available':
        return Colors.green.shade800;
      case 'Used':
        return Colors.blue.shade800;
      case 'Expired':
        return Colors.red.shade800;
      default:
        return Colors.grey.shade800;
    }
  }

  // =====================================================
  // ✅ CHECK-IN (tanggal scan) + kasir hanya setelah scan
  // =====================================================

  DateTime? _latestCheckinAt(CustomerTransaction t) {
    final usedTickets = t.allTickets
        .where((x) => normalizeTicketStatus(x.statusSafe) == 'Used')
        .toList();
    if (usedTickets.isEmpty) return null;

    DateTime safe(DateTime? d) => d ?? DateTime.fromMillisecondsSinceEpoch(0);

    usedTickets.sort((a, b) => safe(b.usedAt).compareTo(safe(a.usedAt)));
    return usedTickets.first.usedAt;
  }

  String _checkinLabelForCustomer(CustomerTransaction t) {
    final dt = _latestCheckinAt(t);
    if (dt == null) return '';
    return _fmtJakarta(dt);
  }

  bool _isMidtransLike(CustomerTransaction t) {
    final pm = (t.paymentMethod ?? '').toUpperCase().trim();

    // kalau backend suatu saat kirim MIDTRANS, tetap kena
    if (pm.contains('MIDTRANS')) return true;

    // channel Midtrans yang umum
    const midtransChannels = {
      'QRIS',
      'GOPAY',
      'SHOPEEPAY',
      'DANA',
      'LINKAJA',
      'OVO',
      'BCA_VA',
      'BNI_VA',
      'BRI_VA',
      'MANDIRI_VA',
      'PERMATA_VA',
      'CIMB_VA',
      'ALFAMART',
      'INDOMARET',
      'AKULAKU',
      'KREDIVO',
      'CC', // kartu kredit (kalau kamu pakai)
    };

    return midtransChannels.contains(pm);
  }

  String _cashierLabelForCustomer(CustomerTransaction t) {
    final isMidtrans = _isMidtransLike(t);

    // ✅ RULE KERAS: MIDTRANS (termasuk QRIS) selalu Biantika
    if (isMidtrans) return 'Biantika';

    // selain midtrans: behavior lama
    final usedTickets = t.allTickets
        .where((x) => normalizeTicketStatus(x.statusSafe) == 'Used')
        .toList();

    if (usedTickets.isEmpty) return '';

    final withName = usedTickets
        .where((x) => x.scannerName.trim().isNotEmpty)
        .toList();

    DateTime safe(DateTime? d) => d ?? DateTime.fromMillisecondsSinceEpoch(0);

    if (withName.isNotEmpty) {
      withName.sort((a, b) => safe(b.usedAt).compareTo(safe(a.usedAt)));

      final latest = withName.first.scannerName.trim();
      final unique = withName
          .map((e) => e.scannerName.trim())
          .where((s) => s.isNotEmpty)
          .toSet();

      if (unique.length > 1) return '$latest (+${unique.length - 1})';
      return latest;
    }

    final rootCashier = (t.cashierName ?? '').trim();
    if (rootCashier.isNotEmpty &&
        rootCashier.toLowerCase() != 'null' &&
        rootCashier != '-') {
      return rootCashier;
    }

    return 'Sudah di-scan (kasir tidak terekam)';
  }

  // =====================================================
  // MERGE (FIXED)
  // =====================================================

  String _ticketKey(CustomerTicket t) {
    final qr = t.qrCodeSafe.trim();
    if (qr.isNotEmpty) return qr;
    final code = (t.code ?? '').trim();
    return code;
  }

  /// Check if ticket key looks like a UUID (old format from initial list)
  bool _isUuidFormat(String key) {
    // UUID format: 8-4-4-4-12 hex characters
    return RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(key);
  }

  CustomerTransaction _merge(
    CustomerTransaction oldT,
    CustomerTransaction newT,
  ) {
    bool isBlank(String? v) {
      final s = (v ?? '').trim();
      if (s.isEmpty) return true;
      final low = s.toLowerCase();
      return low == '-' ||
          low == 'null' ||
          low == 'n/a' ||
          low == 'na' ||
          low == 'none';
    }

    int keepInt(int now, int old) {
      // Jika now > 0, pakai now. Jika not, fallback ke old
      return now > 0 ? now : old;
    }

    String? keep(String? now, String? old) {
      if (isBlank(now)) return isBlank(old) ? now : old;
      return now;
    }

    // ✅ FIX: Jika newT punya tickets dengan format QR code yang benar
    // (bukan UUID), replace semua tickets dari newT
    // Ini menangani kasus where initial transaction punya UUID tickets,
    // tapi API response punya QR code yang benar
    final newTicketsCount = newT.allTickets.length;
    final oldTicketsCount = oldT.allTickets.length;

    final hasNewTicketsWithRealQrCodes = newT.allTickets.any((t) {
      final key = _ticketKey(t);
      return key.isNotEmpty && !_isUuidFormat(key);
    });

    // Jika:
    // 1. newT punya ticket dengan QR code valid (bukan UUID)
    // 2. Jumlah ticket berbeda ATAU old tickets pakai format UUID
    // → langsung replace dengan tickets dari newT
    final shouldReplaceAllTickets =
        hasNewTicketsWithRealQrCodes &&
        (newTicketsCount != oldTicketsCount ||
            oldT.allTickets.any((t) => _isUuidFormat(_ticketKey(t))));

    List<CustomerTransactionDetail> mergedDetails;

    if (newT.details.isNotEmpty) {
      mergedDetails = [];

      for (final oldDetail in oldT.details) {
        final newDetail = newT.details.firstWhere(
          (d) => d.id == oldDetail.id,
          orElse: () => oldDetail,
        );

        // ✅ FIX: Jika shouldReplaceAllTickets, gunakan tickets dari newDetail
        // Jika tidak, lakukan merge logic yang lama
        final List<CustomerTicket> mergedTickets;
        if (shouldReplaceAllTickets) {
          // Langsung gunakan tickets dari API response
          mergedTickets = newDetail.tickets;
        } else {
          // Merge logic yang lama
          final oldTickets = oldDetail.tickets;
          final newTickets = newDetail.tickets;

          final newMap = <String, CustomerTicket>{};
          for (final nt in newTickets) {
            final k = _ticketKey(nt);
            if (k.isNotEmpty) newMap[k] = nt;
          }

          mergedTickets = <CustomerTicket>[];
          final usedKeys = <String>{};

          for (final ot in oldTickets) {
            final k = _ticketKey(ot);
            if (k.isNotEmpty && newMap.containsKey(k)) {
              mergedTickets.add(newMap[k]!);
              usedKeys.add(k);
            } else {
              mergedTickets.add(ot);
              if (k.isNotEmpty) usedKeys.add(k);
            }
          }

          for (final nt in newTickets) {
            final k = _ticketKey(nt);
            if (k.isEmpty) continue;
            if (!usedKeys.contains(k)) mergedTickets.add(nt);
          }
        }

        // ✅ FIX: Gunakan keepInt untuk preserve harga jika new value = 0
        mergedDetails.add(
          CustomerTransactionDetail(
            id: newDetail.id,
            saleEvent: newDetail.saleEvent,
            qty: newDetail.qty,
            companionQty: newDetail.companionQty,

            // ✅ NEW: wajib diisi karena required
            companionPriceAtTransaction: keepInt(
              newDetail.companionPriceAtTransaction,
              oldDetail.companionPriceAtTransaction,
            ),

            priceAtTransaction: keepInt(
              newDetail.priceAtTransaction,
              oldDetail.priceAtTransaction,
            ),
            total: keepInt(newDetail.total, oldDetail.total),
            tickets: mergedTickets,
          ),
        );
      }

      final oldIds = oldT.details.map((e) => e.id).toSet();
      for (final nd in newT.details) {
        if (!oldIds.contains(nd.id)) mergedDetails.add(nd);
      }
    } else {
      mergedDetails = oldT.details;
    }

    return CustomerTransaction(
      id: newT.id.isNotEmpty ? newT.id : oldT.id,
      user: newT.user ?? oldT.user,
      transactionDate: newT.transactionDate,
      grandTotal: newT.grandTotal,
      paymentStatus: newT.paymentStatus,
      paymentMethod: keep(newT.paymentMethod, oldT.paymentMethod),
      customerPhone: keep(newT.customerPhone, oldT.customerPhone),
      cashierName: keep(newT.cashierName, oldT.cashierName),
      customerName: keep(newT.customerName, oldT.customerName),
      createdAt: newT.createdAt,
      updatedAt: newT.updatedAt,
      details: mergedDetails,
      orderId: keep(newT.orderId, oldT.orderId),
      paymentDate: newT.paymentDate ?? oldT.paymentDate,
    );
  }

  // =====================================================
  // UI ROOT
  // =====================================================
  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 1024;

    return BlocConsumer<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
      listener: (context, state) {
        if (state is CustomerSalesDetailLoaded) {
          setState(() {
            _transaction = _merge(_transaction, state.transaction);
          });
          _loadWaSentFlag();
        }

        if (state is CustomerSalesHistoryError) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: isDesktop
              ? null
              : AppBar(
                  title: const Text('Detail Pembelian'),
                  backgroundColor: Colors.blue.shade600,
                  foregroundColor: Colors.white,
                  centerTitle: true,
                ),
          body: _buildContent(
            context,
            isLoading: state is CustomerSalesHistoryLoading,
          ),
        );
      },
    );
  }

  // =====================================================
  // CONTENT
  // =====================================================
  Widget _buildContent(BuildContext context, {required bool isLoading}) {
    final t = _transaction;

    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final isDesktop = MediaQuery.of(context).size.width >= 1024;

    final canShowTickets = _canShowTickets(t);
    final canSendWa = canShowTickets; // ✅ hanya saat PAID & tiket ada

    final d0 = t.details.isNotEmpty ? t.details.first : null;
    final se = d0?.saleEvent;

    final bookingText = _fmtJakarta(t.bookingDate);
    final checkinText = _checkinLabelForCustomer(t);
    final cashierText = _cashierLabelForCustomer(t);

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDesktop)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              _header(t.orderId ?? '-'),
              const SizedBox(height: 16),

              _infoCard('Informasi Transaksi', [
                _rowKV('Tanggal Booking', bookingText),

                if (checkinText.isNotEmpty)
                  _rowKV('Tanggal Check-in', checkinText),

                if (cashierText.isNotEmpty) _rowKV('Nama Kasir', cashierText),

                _rowKV('Nama Customer', t.displayCustomerName),
                _rowKV('Telepon', t.phoneNumber),
                _rowKV('Metode', t.paymentMethod ?? 'N/A'),
                _statusRow('Status', t.paymentStatus),
                _rowKV(
                  'Tiket',
                  'Available: ${t.ticketAvailableCount} • '
                      'Used: ${t.ticketUsedCount} • '
                      'Expired: ${t.ticketExpiredCount}',
                ),
                _rowKV(
                  'Total',
                  currency.format(t.totalAmount),
                  valueColor: Colors.blue.shade700,
                ),
              ]),

              const SizedBox(height: 16),

              _infoCard('Detail Event', [
                _rowKV('Event', t.eventName),
                _rowKV('Lokasi', t.locationName),
                _rowKV('Alamat', t.locationAddress),
                if ((se?.description ?? '').trim().isNotEmpty)
                  _rowKV('Deskripsi', se!.description!.trim()),
                _rowKV(
                  'Harga',
                  // ✅ Priority: total > priceAtTransaction > saleEvent.price
                  d0 != null && d0.total > 0
                      ? currency.format(d0.total)
                      : (d0 != null && d0.priceAtTransaction > 0
                            ? currency.format(d0.priceAtTransaction)
                            : (se != null && se.price > 0
                                  ? currency.format(se.price)
                                  : 'Gratis')),
                ),
                _rowKV('Tiket', '${d0?.qty ?? 0}'),
                _rowKV('Pendamping', '${d0?.companionQty ?? 0}'),
              ]),

              const SizedBox(height: 16),
              if (canSendWa) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: (_waSent || _waSending)
                        ? null
                        : () => _sendTicketsViaServer(),
                    icon: Icon(_waSent ? Icons.check_circle : Icons.send),
                    label: Text(
                      _waSent
                          ? 'WhatsApp sudah dikirim'
                          : (_waSending
                                ? 'Membuka WhatsApp...'
                                : 'Kirim WhatsApp ke Nomor Saya'),
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _waSent
                          ? Colors.grey.shade400
                          : Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (canShowTickets) _qrSection() else _ticketLockedNote(),
              const SizedBox(height: 24),
              const SizedBox(height: 16),
              Center(
                child: CachedNetworkImage(imageUrl: Gambar.logo, height: 30),
              ),
            ],
          ),
        ),
        if (isLoading)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                color: Colors.white.withOpacity(0.35),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
          ),
      ],
    );
  }

  // =====================================================
  // WIDGETS
  // =====================================================
  Widget _header(String orderId) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue.shade500, Colors.blue.shade700],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.receipt_long, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Order ID: $orderId',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoCard(String title, List<Widget> rows) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            ...rows,
          ],
        ),
      ),
    );
  }

  Widget _rowKV(String label, String value, {Color? valueColor}) {
    final w = MediaQuery.of(context).size.width;
    final labelWidth = w >= 1024 ? 160.0 : 130.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: GoogleFonts.poppins(color: Colors.grey.shade600),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: valueColor ?? Colors.grey.shade900,
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(String label, String value) {
    final text = normalizeStatus(value);
    final w = MediaQuery.of(context).size.width;
    final labelWidth = w >= 1024 ? 160.0 : 130.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: GoogleFonts.poppins(color: Colors.grey.shade600),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: statusBg(value),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: statusText(value),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ticketLockedNote() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.lock_outline, color: Colors.orange.shade700),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'QR tiket hanya muncul setelah pembayaran berhasil (Sudah Bayar).',
                style: GoogleFonts.poppins(
                  color: Colors.grey.shade800,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _qrSection() {
    final tickets = _transaction.allTickets;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'QR Tiket Masuk',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            if (tickets.isEmpty)
              Center(
                child: Text(
                  'QR belum tersedia',
                  style: GoogleFonts.poppins(color: Colors.grey),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: tickets.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  mainAxisExtent: 270,
                ),
                itemBuilder: (_, i) =>
                    _qrCardTicket(tickets[i], 'Tiket ${i + 1}'),
              ),
          ],
        ),
      ),
    );
  }

  void _showQrFullscreen(CustomerTicket t, String title) {
    final statusLabel = normalizeTicketStatus(t.statusSafe);
    final bool isUsed = statusLabel == 'Used';
    final String scanBy = _s(t.scannerName).isNotEmpty
        ? _s(t.scannerName)
        : _s(t.cashierName);
    final String checkinAt = t.usedAt != null ? _fmtJakarta(t.usedAt!) : '';

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.85),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Stack(
            children: [
              // ── Tap area luar untuk tutup ──
              GestureDetector(
                onTap: () => Navigator.of(ctx).pop(),
                behavior: HitTestBehavior.opaque,
                child: const SizedBox.expand(),
              ),

              // ── Konten tengah ──
              Center(
                child: GestureDetector(
                  onTap: () {}, // cegah tap konten langsung tutup
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // ── Title + status ──
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                  color: Colors.blue.shade700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: ticketStatusBg(t.statusSafe),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                statusLabel,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: ticketStatusText(t.statusSafe),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // ── QR besar ──
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isUsed ? Colors.grey.shade100 : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isUsed
                                  ? Colors.grey.shade300
                                  : Colors.blue.shade200,
                              width: 2,
                            ),
                          ),
                          child: isUsed
                              ? ColorFiltered(
                                  colorFilter: const ColorFilter.matrix([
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
                                  ]),
                                  child: QrImageView(
                                    data: t.qrCodeSafe,
                                    version: QrVersions.auto,
                                    size: 260,
                                  ),
                                )
                              : QrImageView(
                                  data: t.qrCodeSafe,
                                  version: QrVersions.auto,
                                  size: 260,
                                ),
                        ),

                        // ── Info used ──
                        if (isUsed) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              children: [
                                if (scanBy.isNotEmpty)
                                  Text(
                                    'Di-scan oleh: $scanBy',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                if (checkinAt.isNotEmpty)
                                  Text(
                                    'Check-in: $checkinAt WIB',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // ── Tombol tutup ──
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close),
                            label: Text(
                              'Tutup',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue.shade600,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qrCardTicket(CustomerTicket t, String title) {
    final statusLabel = normalizeTicketStatus(t.statusSafe);
    final bool isUsed = statusLabel == 'Used';

    final String scanBy = _s(t.scannerName).isNotEmpty
        ? _s(t.scannerName)
        : _s(t.cashierName);
    final String checkinAt = t.usedAt != null ? _fmtJakarta(t.usedAt!) : '';

    return GestureDetector(
      onTap: () => _showQrFullscreen(t, title),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.shade200),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: Colors.blue.shade700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: ticketStatusBg(t.statusSafe),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: ticketStatusText(t.statusSafe),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // ── Hint tap ──
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.touch_app, size: 12, color: Colors.blue.shade300),
                const SizedBox(width: 4),
                Text(
                  'Tap untuk perbesar',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: Colors.blue.shade300,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            QrImageView(
              data: t.qrCodeSafe,
              version: QrVersions.auto,
              size: 140,
            ),

            if (isUsed) ...[
              if (scanBy.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Di-scan oleh: $scanBy',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (checkinAt.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Check-in: $checkinAt WIB',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
