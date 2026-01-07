// import 'package:cached_network_image/cached_network_image.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:funderland_indonesia/api/api_client.dart';
// import 'package:funderland_indonesia/assets/gambar.dart';
// import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
// import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
// import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
// import 'package:funderland_indonesia/models/customer_transaction.dart';
// import 'package:google_fonts/google_fonts.dart';
// import 'package:intl/intl.dart';
// import 'package:qr_flutter/qr_flutter.dart';
// import 'package:timezone/timezone.dart' as tz;

// class CustomerSalesDetailScreen extends StatefulWidget {
//   final CustomerTransaction transaction;

//   const CustomerSalesDetailScreen({super.key, required this.transaction});

//   @override
//   State<CustomerSalesDetailScreen> createState() =>
//       _CustomerSalesDetailScreenState();
// }

// class _CustomerSalesDetailScreenState extends State<CustomerSalesDetailScreen> {
//   late CustomerTransaction _transaction;

//   @override
//   void initState() {
//     super.initState();
//     _transaction = widget.transaction;

//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       _loadDetail();
//     });
//   }

//   void _loadDetail() {
//     context.read<CustomerSalesHistoryBloc>().add(
//       LoadCustomerSalesDetail(salesId: _transaction.id),
//     );
//   }

//   // =====================================================
//   // HELPERS
//   // =====================================================
//   DateTime _toJakartaTime(DateTime utc) {
//     final jakarta = tz.getLocation('Asia/Jakarta');
//     return tz.TZDateTime.from(utc, jakarta);
//   }

//   String normalizeStatus(String s) {
//     final v = s.toLowerCase().trim();
//     if (['paid', 'lunas', 'sudah bayar', 'success', 'berhasil'].contains(v)) {
//       return 'Sudah Bayar';
//     }
//     if (['pending', 'diproses', 'processing', 'menunggu'].contains(v)) {
//       return 'Pending';
//     }
//     if (['failed', 'gagal', 'batal', 'cancelled', 'ditolak'].contains(v)) {
//       return 'Gagal';
//     }
//     if (['expired', 'kadaluarsa'].contains(v)) {
//       return 'Kadaluarsa';
//     }
//     return 'Tidak Diketahui';
//   }

//   Color statusBg(String s) {
//     switch (normalizeStatus(s)) {
//       case 'Sudah Bayar':
//         return Colors.green.shade100;
//       case 'Pending':
//         return Colors.orange.shade100;
//       case 'Gagal':
//         return Colors.red.shade100;
//       case 'Kadaluarsa':
//         return Colors.purple.shade100;
//       default:
//         return Colors.grey.shade200;
//     }
//   }

//   Color statusText(String s) {
//     switch (normalizeStatus(s)) {
//       case 'Sudah Bayar':
//         return Colors.green.shade800;
//       case 'Pending':
//         return Colors.orange.shade800;
//       case 'Gagal':
//         return Colors.red.shade800;
//       case 'Kadaluarsa':
//         return Colors.purple.shade800;
//       default:
//         return Colors.grey.shade800;
//     }
//   }

//   bool _isPaid(String s) => normalizeStatus(s) == 'Sudah Bayar';

//   // =====================================================
//   // MERGE (biar field kasir/customer gak ilang pas load detail)
//   // =====================================================
//   CustomerTransaction _merge(
//     CustomerTransaction oldT,
//     CustomerTransaction newT,
//   ) {
//     bool isBlank(String? v) {
//       final s = (v ?? '').trim();
//       if (s.isEmpty) return true;
//       final low = s.toLowerCase();
//       return low == '-' ||
//           low == 'null' ||
//           low == 'n/a' ||
//           low == 'na' ||
//           low == 'none';
//     }

//     String? keep(String? now, String? old) {
//       // kalau "now" kosong/placeholder -> pakai "old"
//       if (isBlank(now)) {
//         return isBlank(old) ? now : old;
//       }
//       return now;
//     }

//     final mergedDetails = newT.details.isEmpty ? oldT.details : newT.details;

//     return CustomerTransaction(
//       id: newT.id,
//       user: newT.user ?? oldT.user,
//       transactionDate: newT.transactionDate,
//       grandTotal: newT.grandTotal,
//       paymentStatus: newT.paymentStatus,
//       paymentMethod: keep(newT.paymentMethod, oldT.paymentMethod),
//       customerPhone: keep(newT.customerPhone, oldT.customerPhone),

//       // ✅ ini yang penting: jangan biarkan "-" menimpa nama kasir lama
//       cashierName: keep(newT.cashierName, oldT.cashierName),

//       customerName: keep(newT.customerName, oldT.customerName),
//       createdAt: newT.createdAt,
//       updatedAt: newT.updatedAt,
//       details: mergedDetails,
//       orderId: keep(newT.orderId, oldT.orderId),
//     );
//   }

//   // =====================================================
//   // UI ROOT
//   // =====================================================
//   @override
//   Widget build(BuildContext context) {
//     final isDesktop = MediaQuery.of(context).size.width >= 1024;

//     return BlocConsumer<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
//       listener: (context, state) {
//         // ✅ state detail harus bawa CustomerTransaction
//         if (state is CustomerSalesDetailLoaded) {
//           setState(() {
//             _transaction = _merge(_transaction, state.transaction);
//           });
//         }

//         if (state is CustomerSalesHistoryError) {
//           ScaffoldMessenger.of(
//             context,
//           ).showSnackBar(SnackBar(content: Text(state.message)));
//         }
//       },
//       builder: (context, state) {
//         return Scaffold(
//           appBar: isDesktop
//               ? null
//               : AppBar(
//                   title: const Text('Detail Pembelian'),
//                   backgroundColor: Colors.blue.shade600,
//                   foregroundColor: Colors.white,
//                   centerTitle: true,
//                 ),
//           body: _buildContent(
//             context,
//             isLoading: state is CustomerSalesHistoryLoading,
//           ),
//         );
//       },
//     );
//   }

//   // =====================================================
//   // CONTENT
//   // =====================================================
//   Widget _buildContent(BuildContext context, {required bool isLoading}) {
//     final t = _transaction;
//     final currency = NumberFormat.currency(
//       locale: 'id_ID',
//       symbol: 'Rp ',
//       decimalDigits: 0,
//     );
//     final dateFmt = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');
//     final isDesktop = MediaQuery.of(context).size.width >= 1024;

//     return Stack(
//       children: [
//         SingleChildScrollView(
//           padding: const EdgeInsets.all(20),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               if (isDesktop)
//                 Padding(
//                   padding: const EdgeInsets.only(bottom: 16),
//                   child: Align(
//                     alignment: Alignment.centerLeft,
//                     child: IconButton(
//                       icon: const Icon(Icons.arrow_back),
//                       onPressed: () => Navigator.of(context).pop(),
//                     ),
//                   ),
//                 ),
//               _header(t.orderId ?? '-'),
//               const SizedBox(height: 16),

//               _infoCard('Informasi Transaksi', [
//                 _rowKV(
//                   'Tanggal',
//                   dateFmt.format(_toJakartaTime(t.bookingDate)),
//                 ),
//                 _rowKV('Nama Kasir', t.displayCashierName), // ✅ langsung
//                 _rowKV('Nama Customer', t.displayCustomerName), // ✅ langsung
//                 _rowKV('Telepon', t.phoneNumber), // ✅ langsung
//                 _rowKV('Metode', t.paymentMethod ?? 'N/A'),
//                 _statusRow('Status', t.paymentStatus),
//                 _rowKV(
//                   'Total',
//                   currency.format(t.totalAmount),
//                   valueColor: Colors.blue.shade700,
//                 ),
//               ]),

//               const SizedBox(height: 16),

//               _infoCard('Detail Event', [
//                 _rowKV('Event', t.eventName),
//                 _rowKV(
//                   'Harga',
//                   t.details.isNotEmpty && t.details.first.priceAtTransaction > 0
//                       ? currency.format(t.details.first.priceAtTransaction)
//                       : 'Gratis',
//                 ),
//                 _rowKV(
//                   'Tiket',
//                   '${t.details.isNotEmpty ? t.details.first.qty : 0}',
//                 ),
//                 _rowKV(
//                   'Pendamping',
//                   '${t.details.isNotEmpty ? t.details.first.companionQty : 0}',
//                 ),
//               ]),

//               const SizedBox(height: 16),

//               _qrSection(),

//               const SizedBox(height: 24),

//               if (_isPaid(t.paymentStatus)) _sendWAButton(),

//               const SizedBox(height: 16),

//               Center(
//                 child: CachedNetworkImage(imageUrl: Gambar.logo, height: 30),
//               ),
//             ],
//           ),
//         ),
//         if (isLoading)
//           Positioned.fill(
//             child: IgnorePointer(
//               child: Container(
//                 color: Colors.white.withOpacity(0.35),
//                 child: const Center(child: CircularProgressIndicator()),
//               ),
//             ),
//           ),
//       ],
//     );
//   }

//   // =====================================================
//   // WIDGETS
//   // =====================================================
//   Widget _header(String orderId) {
//     return Card(
//       elevation: 2,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       child: Container(
//         padding: const EdgeInsets.all(20),
//         decoration: BoxDecoration(
//           gradient: LinearGradient(
//             colors: [Colors.blue.shade500, Colors.blue.shade700],
//           ),
//           borderRadius: BorderRadius.circular(12),
//         ),
//         child: Row(
//           children: [
//             const Icon(Icons.receipt_long, color: Colors.white),
//             const SizedBox(width: 12),
//             Expanded(
//               child: Text(
//                 'Order ID: $orderId',
//                 style: GoogleFonts.poppins(
//                   color: Colors.white,
//                   fontWeight: FontWeight.w600,
//                 ),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _infoCard(String title, List<Widget> rows) {
//     return Card(
//       elevation: 2,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       child: Padding(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Text(
//               title,
//               style: GoogleFonts.poppins(
//                 fontWeight: FontWeight.bold,
//                 fontSize: 16,
//               ),
//             ),
//             const SizedBox(height: 12),
//             ...rows,
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _rowKV(String label, String value, {Color? valueColor}) {
//     final w = MediaQuery.of(context).size.width;
//     final labelWidth = w >= 1024 ? 160.0 : 130.0;

//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 6),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           SizedBox(
//             width: labelWidth,
//             child: Text(
//               label,
//               style: GoogleFonts.poppins(color: Colors.grey.shade600),
//             ),
//           ),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Text(
//               value,
//               style: GoogleFonts.poppins(
//                 fontWeight: FontWeight.w600,
//                 color: valueColor ?? Colors.grey.shade900,
//               ),
//               softWrap: true,
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _statusRow(String label, String value) {
//     final text = normalizeStatus(value);
//     final w = MediaQuery.of(context).size.width;
//     final labelWidth = w >= 1024 ? 160.0 : 130.0;

//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 6),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           SizedBox(
//             width: labelWidth,
//             child: Text(
//               label,
//               style: GoogleFonts.poppins(color: Colors.grey.shade600),
//             ),
//           ),
//           const SizedBox(width: 12),
//           Container(
//             padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//             decoration: BoxDecoration(
//               color: statusBg(value),
//               borderRadius: BorderRadius.circular(8),
//             ),
//             child: Text(
//               text,
//               style: GoogleFonts.poppins(
//                 fontSize: 12,
//                 fontWeight: FontWeight.w700,
//                 color: statusText(value),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _qrSection() {
//     final qrs = _transaction.ticketQRCodes;

//     return Card(
//       elevation: 2,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       child: Padding(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Text(
//               'QR Tiket Masuk',
//               style: GoogleFonts.poppins(
//                 fontWeight: FontWeight.bold,
//                 fontSize: 16,
//               ),
//             ),
//             const SizedBox(height: 12),
//             if (qrs.isEmpty)
//               Center(
//                 child: Text(
//                   'QR belum tersedia',
//                   style: GoogleFonts.poppins(color: Colors.grey),
//                 ),
//               )
//             else
//               GridView.builder(
//                 shrinkWrap: true,
//                 physics: const NeverScrollableScrollPhysics(),
//                 itemCount: qrs.length,
//                 gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
//                   crossAxisCount: 2,
//                   crossAxisSpacing: 16,
//                   mainAxisSpacing: 16,
//                   mainAxisExtent: 220,
//                 ),
//                 itemBuilder: (_, i) => _qrCard(qrs[i], 'Tiket ${i + 1}'),
//               ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _qrCard(String qr, String title) {
//     return Container(
//       decoration: BoxDecoration(
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: Colors.blue.shade200),
//       ),
//       padding: const EdgeInsets.all(12),
//       child: Column(
//         children: [
//           Text(
//             title,
//             style: GoogleFonts.poppins(
//               fontWeight: FontWeight.w600,
//               color: Colors.blue.shade700,
//             ),
//           ),
//           const SizedBox(height: 8),
//           QrImageView(data: qr, version: QrVersions.auto, size: 140),
//           const SizedBox(height: 8),
//           Text(
//             qr,
//             maxLines: 1,
//             overflow: TextOverflow.ellipsis,
//             style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _sendWAButton() {
//     return SizedBox(
//       width: double.infinity,
//       child: ElevatedButton.icon(
//         icon: const Icon(Icons.send),
//         label: const Text('Kirim Semua QR ke WhatsApp'),
//         style: ElevatedButton.styleFrom(
//           backgroundColor: Colors.green.shade600,
//           foregroundColor: Colors.white,
//         ),
//         onPressed: _sendAllQRCodesToWhatsApp,
//       ),
//     );
//   }

//   Future<void> _sendAllQRCodesToWhatsApp() async {
//     final api = context.read<ApiClient>();
//     final qrs = _transaction.ticketQRCodes;
//     if (qrs.isEmpty) return;

//     int success = 0;
//     for (final qr in qrs) {
//       try {
//         await api.sendWhatsAppQR(
//           phoneNumber: _transaction.phoneNumber == 'N/A'
//               ? ''
//               : _transaction.phoneNumber,
//           qrData: qr,
//           eventName: _transaction.eventName,
//         );
//         success++;
//       } catch (_) {}
//     }

//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(
//           success == qrs.length
//               ? '✅ Semua QR terkirim'
//               : '⚠️ $success dari ${qrs.length} QR terkirim',
//         ),
//       ),
//     );
//   }
// }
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

  @override
  void initState() {
    super.initState();
    _transaction = widget.transaction;

    WidgetsBinding.instance.addPostFrameCallback((_) {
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
  DateTime _toJakartaTime(DateTime utc) {
    final jakarta = tz.getLocation('Asia/Jakarta');
    return tz.TZDateTime.from(utc, jakarta);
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
  // MERGE
  // =====================================================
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

    String? keep(String? now, String? old) {
      if (isBlank(now)) return isBlank(old) ? now : old;
      return now;
    }

    final mergedDetails = newT.details.isEmpty ? oldT.details : newT.details;

    return CustomerTransaction(
      id: newT.id,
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
          setState(
            () => _transaction = _merge(_transaction, state.transaction),
          );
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
    final dateFmt = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');
    final isDesktop = MediaQuery.of(context).size.width >= 1024;

    final canShowTickets = _canShowTickets(t);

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
                _rowKV(
                  'Tanggal',
                  dateFmt.format(_toJakartaTime(t.bookingDate)),
                ),
                _rowKV('Nama Kasir', t.displayCashierName),
                _rowKV('Nama Customer', t.displayCustomerName),
                _rowKV('Telepon', t.phoneNumber),
                _rowKV('Metode', t.paymentMethod ?? 'N/A'),
                _statusRow('Status', t.paymentStatus),

                // monitor tiket (boleh tetap tampil walau belum bayar)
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
                _rowKV(
                  'Harga',
                  t.details.isNotEmpty && t.details.first.priceAtTransaction > 0
                      ? currency.format(t.details.first.priceAtTransaction)
                      : 'Gratis',
                ),
                _rowKV(
                  'Tiket',
                  '${t.details.isNotEmpty ? t.details.first.qty : 0}',
                ),
                _rowKV(
                  'Pendamping',
                  '${t.details.isNotEmpty ? t.details.first.companionQty : 0}',
                ),
              ]),

              const SizedBox(height: 16),

              // ✅ QR cuma muncul kalau sudah bayar
              if (canShowTickets) _qrSection() else _ticketLockedNote(),

              const SizedBox(height: 24),

              // ✅ tombol WA juga cuma kalau sudah bayar + ada ticket available
              if (canShowTickets && t.ticketAvailableCount > 0) _sendWAButton(),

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

  // ✅ Card info kalau belum bayar / status tidak diketahui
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

  // ✅ show tickets with status badges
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
                  mainAxisExtent: 245,
                ),
                itemBuilder: (_, i) =>
                    _qrCardTicket(tickets[i], 'Tiket ${i + 1}'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _qrCardTicket(CustomerTicket t, String title) {
    final statusLabel = normalizeTicketStatus(t.status);

    return Container(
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
                  color: ticketStatusBg(t.status),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: ticketStatusText(t.status),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          QrImageView(data: t.qrCode, version: QrVersions.auto, size: 140),
          const SizedBox(height: 8),
          Text(
            t.qrCode,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _sendWAButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        icon: const Icon(Icons.send),
        label: const Text('Kirim QR Available ke WhatsApp'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green.shade600,
          foregroundColor: Colors.white,
        ),
        onPressed: _sendAllQRCodesToWhatsApp,
      ),
    );
  }

  Future<void> _sendAllQRCodesToWhatsApp() async {
    final api = context.read<ApiClient>();

    // hanya kirim yang available
    final qrs = _transaction.allTickets
        .where((t) => t.status == 'available')
        .map((t) => t.qrCode)
        .where((qr) => qr.trim().isNotEmpty)
        .toList();

    if (qrs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada tiket available untuk dikirim'),
        ),
      );
      return;
    }

    int success = 0;
    for (final qr in qrs) {
      try {
        await api.sendWhatsAppQR(
          phoneNumber: _transaction.phoneNumber == 'N/A'
              ? ''
              : _transaction.phoneNumber,
          qrData: qr,
          eventName: _transaction.eventName,
        );
        success++;
      } catch (_) {}
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success == qrs.length
              ? '✅ Semua QR available terkirim'
              : '⚠️ $success dari ${qrs.length} QR available terkirim',
        ),
      ),
    );
  }
}
