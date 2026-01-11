// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/customer_auth_repository.dart';
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';

class SalesDetailScreen extends StatefulWidget {
  final String salesId;

  const SalesDetailScreen({super.key, required this.salesId});

  @override
  State<SalesDetailScreen> createState() => _SalesDetailScreenState();
}

class _SalesDetailScreenState extends State<SalesDetailScreen> {
  // =========================
  // STATUS HELPERS
  // =========================
  bool _isPaid(String status) {
    final s = status.toLowerCase().trim();
    return s.contains('lunas') ||
        s.contains('paid') ||
        s.contains('sudah bayar');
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
    return s.contains('failed') || s.contains('gagal') || s.contains('error');
  }

  // =========================
  // DEVICE BREAKPOINT
  // =========================
  ({bool isDesktop, bool isTablet}) _device(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final isDesktop = w >= 1024;
    final isTablet = w >= 768 && w < 1024;
    return (isDesktop: isDesktop, isTablet: isTablet);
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

  @override
  void initState() {
    super.initState();

    // Staff detail selalu jalan
    context.read<SalesHistoryBloc>().add(
      LoadSalesDetail(salesId: widget.salesId),
    );

    // Customer detail hanya kalau ada token customer
    Future.microtask(() async {
      try {
        final repo = context.read<CustomerAuthRepository>();
        final token = await repo.getCustomerToken();

        if (!mounted) return;

        if (token != null && token.trim().isNotEmpty) {
          context.read<CustomerSalesHistoryBloc>().add(
            LoadCustomerSalesDetail(salesId: widget.salesId),
          );
        }
      } catch (_) {
        // diam saja
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _device(context);
    final isDesktop = d.isDesktop;
    final isTablet = d.isTablet;

    return Scaffold(
      // ✅ AppBar selalu ada, jadi MOBILE juga punya tombol kembali
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Detail Transaksi'),
        centerTitle: !(isDesktop || isTablet),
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
                // suppress error customer kalau staff sudah sukses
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
    final d = _device(context);
    final isDesktop = d.isDesktop;
    final isTablet = d.isTablet;

    final tickets = tx.allTickets;
    final status = tx.paymentStatus;
    final total = tx.grandTotal;

    final d0 = tx.details.isNotEmpty ? tx.details.first : null;
    final se = d0?.saleEvent;

    final canShareQr = tickets.any((t) => t.qrCode.trim().isNotEmpty);

    return _baseScaffold(
      context,
      isDesktop: isDesktop,
      isTablet: isTablet,
      onShareQr: canShareQr ? () => _shareCustomerQRTicketsAsImages(tx) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeaderInfo(
            context,
            isDesktop: isDesktop,
            isTablet: isTablet,
            orderId: (tx.orderId ?? tx.id).toString(),
            transactionDateText: _dateFmt.format(tx.transactionDate),
            customerName: tx.displayCustomerName,
            customerPhone: tx.phoneNumber,
            cashierName: tx.displayCashierName,
            paymentStatus: status,
            paymentMethod: (tx.paymentMethod?.trim().isNotEmpty == true)
                ? tx.paymentMethod!.trim()
                : 'N/A',
          ),
          const SizedBox(height: 24),
          _cardEventInfo(
            context,
            isDesktop: isDesktop,
            eventName: tx.eventName,
            lokasi: se?.displayLocationName ?? '-',
            alamat: se?.displayAddress ?? '-',
            deskripsi: (se?.description ?? '').trim(),
            hargaTiket: se?.price ?? 0,
            qtyUtama: d0?.qty ?? 0,
            qtyPendamping: d0?.companionQty ?? 0,
            totalHargaText: _currency.format(total),
            totalTiketText: tickets.length.toString(),
          ),
          const SizedBox(height: 24),
          _cardQrOrInfo(
            context,
            isDesktop: isDesktop,
            isTablet: isTablet,
            tickets: tickets,
          ),
          const SizedBox(height: 24),
          if (_isPaid(status)) _sendAllQrToWhatsAppButton(context, tx),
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

  Widget _sendAllQrToWhatsAppButton(
    BuildContext context,
    CustomerTransaction tx,
  ) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () async {
          try {
            final apiClient = context.read<ApiClient>();
            final qrCodes = tx.ticketQRCodes;

            if (qrCodes.isEmpty) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('❌ QR belum tersedia'),
                  backgroundColor: Colors.red,
                ),
              );
              return;
            }

            int successCount = 0;
            for (final qr in qrCodes) {
              try {
                await apiClient.sendWhatsAppQR(
                  phoneNumber: tx.phoneNumber,
                  qrData: qr,
                  eventName: tx.eventName,
                );
                successCount++;
              } catch (_) {}
            }

            if (!mounted) return;

            if (successCount == qrCodes.length) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '✅ Semua ${qrCodes.length} QR Code berhasil dikirim ke WhatsApp',
                  ),
                  backgroundColor: Colors.green,
                ),
              );
            } else if (successCount > 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '⚠️ $successCount dari ${qrCodes.length} QR Code berhasil dikirim',
                  ),
                  backgroundColor: Colors.orange,
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('❌ Gagal mengirim QR Code'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          } catch (e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('❌ Gagal kirim QR Code: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        icon: const Icon(Icons.send),
        label: const Text('Kirim Semua QR Code ke WhatsApp'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  // =========================================================
  // STAFF VIEW (fallback)
  // =========================================================
  Widget _buildDetailFromStaff(BuildContext context, Transaction tx) {
    final d = _device(context);
    final isDesktop = d.isDesktop;
    final isTablet = d.isTablet;

    final status = tx.paymentStatus;
    final total = tx.grandTotal ?? 0;

    final d0 = tx.details.isNotEmpty ? tx.details.first : null;
    final se = d0?.saleEvent;

    final tickets = tx.allTickets;
    final canShareQr = tickets.any((t) => t.qrCode.trim().isNotEmpty);

    return _baseScaffold(
      context,
      isDesktop: isDesktop,
      isTablet: isTablet,
      onShareQr: canShareQr ? () => _shareStaffTicketsAsImages(tx) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeaderInfo(
            context,
            isDesktop: isDesktop,
            isTablet: isTablet,
            orderId: (tx.orderId ?? tx.id),
            transactionDateText: _dateFmt.format(tx.transactionDate),
            customerName: (tx.customerName ?? '-'),
            customerPhone: (tx.customerPhone ?? '-'),
            cashierName: (tx.cashierName ?? '-'),
            paymentStatus: status,
            paymentMethod: (tx.paymentMethod?.trim().isNotEmpty == true)
                ? tx.paymentMethod!.trim()
                : 'N/A',
          ),
          const SizedBox(height: 24),
          _cardEventInfo(
            context,
            isDesktop: isDesktop,
            eventName: tx.eventName,
            lokasi: se?.displayLocationName ?? '-',
            alamat: se?.displayAddress ?? '-',
            deskripsi: (se?.description ?? '').trim(),
            hargaTiket: se?.price ?? 0,
            qtyUtama: d0?.qty ?? 0,
            qtyPendamping: d0?.companionQty ?? 0,
            totalHargaText: _currency.format(total),
            totalTiketText: tx.totalTicketCount.toString(),
          ),
          const SizedBox(height: 24),
          _cardQrOrInfo(
            context,
            isDesktop: isDesktop,
            isTablet: isTablet,
            tickets: tickets,
          ),
          const SizedBox(height: 12),
          Center(child: Image.network(Gambar.logo, height: 40)),
        ],
      ),
    );
  }

  // =========================================================
  // BASE LAYOUT (+ optional Share button)
  // =========================================================
  Widget _baseScaffold(
    BuildContext context, {
    required bool isDesktop,
    required bool isTablet,
    required Widget child,
    VoidCallback? onShareQr,
  }) {
    final bottomPad = onShareQr != null ? 110.0 : 24.0;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.grey.shade50, Colors.white, Colors.grey.shade50],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 32 : 16,
              isDesktop ? 32 : 16,
              isDesktop ? 32 : 16,
              bottomPad,
            ),
            child: child,
          ),
          if (onShareQr != null)
            Positioned(
              right: isDesktop ? 32 : 16,
              bottom: isDesktop ? 32 : 16,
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
    required bool isTablet,
    required String orderId,
    required String transactionDateText,
    required String customerName,
    required String customerPhone,
    required String cashierName,
    required String paymentStatus,
    required String paymentMethod,
  }) {
    return Card(
      elevation: isDesktop ? 4 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
      ),
      child: Padding(
        padding: EdgeInsets.all(isDesktop ? 24.0 : 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.receipt_long,
                    color: Colors.blue.shade600,
                    size: isDesktop ? 24 : 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Informasi Transaksi',
                  style: GoogleFonts.poppins(
                    fontSize: isDesktop ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (isDesktop || isTablet)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _buildInfoRow(
                          'Order ID',
                          orderId.isNotEmpty ? orderId : '-',
                        ),
                        _buildInfoRow('Tanggal Transaksi', transactionDateText),
                        _buildInfoRow(
                          'Nama Customer',
                          customerName.isNotEmpty ? customerName : '-',
                        ),
                        _buildInfoRow(
                          'No. HP Customer',
                          customerPhone.isNotEmpty ? customerPhone : '-',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 32),
                  Expanded(
                    child: Column(
                      children: [
                        _buildInfoRow(
                          'Nama Kasir',
                          cashierName.isNotEmpty ? cashierName : '-',
                        ),
                        _buildInfoRowWithWidget(
                          'Status Pembayaran',
                          _buildPaymentStatusBadge(paymentStatus),
                        ),
                        _buildInfoRow(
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
                children: [
                  _buildInfoRow('Order ID', orderId.isNotEmpty ? orderId : '-'),
                  _buildInfoRow('Tanggal Transaksi', transactionDateText),
                  _buildInfoRow(
                    'Nama Customer',
                    customerName.isNotEmpty ? customerName : '-',
                  ),
                  _buildInfoRow(
                    'No. HP Customer',
                    customerPhone.isNotEmpty ? customerPhone : '-',
                  ),
                  _buildInfoRow(
                    'Nama Kasir',
                    cashierName.isNotEmpty ? cashierName : '-',
                  ),
                  _buildInfoRowWithWidget(
                    'Status Pembayaran',
                    _buildPaymentStatusBadge(paymentStatus),
                  ),
                  _buildInfoRow(
                    'Metode Pembayaran',
                    paymentMethod.isNotEmpty ? paymentMethod : 'N/A',
                  ),
                ],
              ),
          ],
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

    // ✅ tambahan
    required String lokasi,
    required String alamat,
    required String deskripsi,
    required int hargaTiket,
    required int qtyUtama,
    required int qtyPendamping,
  }) {
    return Card(
      elevation: isDesktop ? 4 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
      ),
      child: Padding(
        padding: EdgeInsets.all(isDesktop ? 24.0 : 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.event,
                    color: Colors.green.shade600,
                    size: isDesktop ? 24 : 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Detail Event',
                  style: GoogleFonts.poppins(
                    fontSize: isDesktop ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            _buildInfoRow('Nama Event', eventName.isNotEmpty ? eventName : '-'),
            _buildInfoRow('Lokasi', lokasi.trim().isNotEmpty ? lokasi : '-'),
            _buildInfoRow('Alamat', alamat.trim().isNotEmpty ? alamat : '-'),

            if (deskripsi.trim().isNotEmpty)
              _buildInfoRow('Deskripsi', deskripsi),

            if (hargaTiket > 0)
              _buildInfoRow('Harga Tiket', _currency.format(hargaTiket)),

            if (qtyUtama > 0 || qtyPendamping > 0) ...[
              _buildInfoRow('Qty Tiket Utama', qtyUtama.toString()),
              _buildInfoRow('Qty Pendamping', qtyPendamping.toString()),
            ],

            _buildInfoRow('Total Harga', totalHargaText),
            _buildInfoRow('Total Tiket', totalTiketText),
          ],
        ),
      ),
    );
  }

  // QR section atau info "QR belum tersedia"
  Widget _cardQrOrInfo(
    BuildContext context, {
    required bool isDesktop,
    required bool isTablet,
    required List<CustomerTicket> tickets,
  }) {
    if (tickets.isEmpty) {
      return Card(
        elevation: isDesktop ? 4 : 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
        ),
        child: Padding(
          padding: EdgeInsets.all(isDesktop ? 24.0 : 16.0),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.orange.shade700),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'QR belum tersedia untuk transaksi ini.',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.grey.shade800,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _cardQrSection(
      context,
      isDesktop: isDesktop,
      isTablet: isTablet,
      tickets: tickets,
    );
  }

  Widget _cardQrSection(
    BuildContext context, {
    required bool isDesktop,
    required bool isTablet,
    required List<CustomerTicket> tickets,
  }) {
    return Card(
      elevation: isDesktop ? 4 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
      ),
      child: Padding(
        padding: EdgeInsets.all(isDesktop ? 24.0 : 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.purple.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.qr_code,
                    color: Colors.purple.shade600,
                    size: isDesktop ? 24 : 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'QR Code Tiket Masuk',
                  style: GoogleFonts.poppins(
                    fontSize: isDesktop ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _qrGrid(tickets: tickets, isDesktop: isDesktop, isTablet: isTablet),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // QR GRID
  // =========================================================
  Widget _qrGrid({
    required List<CustomerTicket> tickets,
    required bool isDesktop,
    required bool isTablet,
  }) {
    final screenW = MediaQuery.of(context).size.width;

    int crossAxisCount;
    if (isDesktop) {
      crossAxisCount = 3;
    } else if (isTablet) {
      crossAxisCount = 2;
    } else {
      // HP kecil 1 kolom biar QR bisa besar
      crossAxisCount = screenW < 380 ? 1 : 2;
    }

    final double mainAxisExtent = isDesktop
        ? 320
        : (isTablet ? 300 : (crossAxisCount == 1 ? 360 : 300));

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: isDesktop ? 20 : 14,
        mainAxisSpacing: isDesktop ? 20 : 14,
        mainAxisExtent: mainAxisExtent,
      ),
      itemCount: tickets.length,
      itemBuilder: (_, i) {
        final qrData = tickets[i].qrCode;
        final upper = qrData.toUpperCase();
        final isCompanion =
            upper.contains('COMPANION') || upper.contains('PENDAMPING');
        return _buildQRCard(qrData, isCompanion ? 'Pendamping' : 'Tiket');
      },
    );
  }

  // =========================================================
  // SHARE QR (Customer)
  // =========================================================
  Future<void> _shareCustomerQRTicketsAsImages(CustomerTransaction tx) async {
    try {
      final tickets = tx.allTickets;
      if (tickets.isEmpty) return;

      final List<XFile> qrImages = [];

      for (int i = 0; i < tickets.length; i++) {
        final qrData = tickets[i].qrCode;
        if (qrData.trim().isEmpty) continue;

        final qrPainter = QrPainter(
          data: qrData,
          version: QrVersions.auto,
          gapless: false,
          color: const Color(0xFF000000),
          emptyColor: const Color(0xFFFFFFFF),
        );

        final picData = await qrPainter.toImageData(300);
        if (picData != null) {
          final bytes = picData.buffer.asUint8List();
          final tempDir = await path_provider.getTemporaryDirectory();
          final fileName = '${tx.orderId ?? tx.id}_tiket_${i + 1}.png';
          final filePath = '${tempDir.path}/$fileName';
          final file = File(filePath);
          await file.writeAsBytes(bytes);
          qrImages.add(XFile(filePath, mimeType: 'image/png'));
        }
      }

      if (qrImages.isNotEmpty) {
        await Share.shareXFiles(
          qrImages,
          text:
              '🎫 Tiket Event ${tx.eventName}\n📋 Order ID: ${tx.orderId ?? ""}\n\nSilakan scan QR code untuk masuk ke event.',
          subject: 'QR Code Tiket Event',
        );

        for (final image in qrImages) {
          try {
            await File(image.path).delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  // =========================================================
  // SHARE QR (Staff Transaction)
  // =========================================================
  Future<void> _shareStaffTicketsAsImages(Transaction tx) async {
    try {
      final tickets = tx.allTickets;
      if (tickets.isEmpty) return;

      final List<XFile> qrImages = [];

      for (int i = 0; i < tickets.length; i++) {
        final qrData = tickets[i].qrCode;
        if (qrData.trim().isEmpty) continue;

        final qrPainter = QrPainter(
          data: qrData,
          version: QrVersions.auto,
          gapless: false,
          color: const Color(0xFF000000),
          emptyColor: const Color(0xFFFFFFFF),
        );

        final picData = await qrPainter.toImageData(300);
        if (picData != null) {
          final bytes = picData.buffer.asUint8List();
          final tempDir = await path_provider.getTemporaryDirectory();
          final fileName = '${tx.orderId ?? tx.id}_tiket_${i + 1}.png';
          final filePath = '${tempDir.path}/$fileName';
          final file = File(filePath);
          await file.writeAsBytes(bytes);
          qrImages.add(XFile(filePath, mimeType: 'image/png'));
        }
      }

      if (qrImages.isNotEmpty) {
        await Share.shareXFiles(
          qrImages,
          text:
              '🎫 Tiket Event ${tx.eventName}\n📋 Order ID: ${tx.orderId ?? ""}\n\nSilakan scan QR code untuk masuk ke event.',
          subject: 'QR Code Tiket Event',
        );

        for (final image in qrImages) {
          try {
            await File(image.path).delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  // =========================================================
  // UI SMALL WIDGETS
  // =========================================================
  Widget _buildInfoRowWithWidget(String label, Widget widget) {
    final d = _device(context);
    final isDesktop = d.isDesktop;
    final isTablet = d.isTablet;

    final labelWidth = isDesktop ? 170.0 : (isTablet ? 150.0 : 130.0);
    final fontSize = isDesktop ? 15.0 : (isTablet ? 14.0 : 13.0);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: Colors.grey.shade200, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade100,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Container(
            width: 2,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 16.0),
            decoration: BoxDecoration(
              color: Colors.blue.shade200,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: widget,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value, {
    bool isStrikethrough = false,
  }) {
    final d = _device(context);
    final isDesktop = d.isDesktop;
    final isTablet = d.isTablet;

    final labelWidth = isDesktop ? 170.0 : (isTablet ? 150.0 : 130.0);
    final fontSize = isDesktop ? 15.0 : (isTablet ? 14.0 : 13.0);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: Colors.grey.shade200, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade100,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Container(
            width: 2,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 16.0),
            decoration: BoxDecoration(
              color: Colors.blue.shade200,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
                decoration: isStrikethrough ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQRCard(String qrData, String type) {
    final d = _device(context);
    final isDesktop = d.isDesktop;
    final isTablet = d.isTablet;

    return Card(
      elevation: isDesktop ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
      ),
      child: Padding(
        padding: EdgeInsets.all(isDesktop ? 16 : 12),
        child: LayoutBuilder(
          builder: (context, c) {
            final maxQr = isDesktop ? 180.0 : (isTablet ? 170.0 : 160.0);
            final available = c.maxWidth - 24;
            final qrSize = available.clamp(120.0, maxQr);

            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  type,
                  style: GoogleFonts.poppins(
                    fontSize: isDesktop ? 14 : 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: SizedBox(
                    width: qrSize,
                    height: qrSize,
                    child: QrImageView(
                      data: qrData.trim().isNotEmpty
                          ? qrData
                          : 'QR_NOT_AVAILABLE',
                      version: QrVersions.auto,
                      size: qrSize,
                      gapless: false,
                    ),
                  ),
                ),
              ],
            );
          },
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: textColor.withOpacity(0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              displayText,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
