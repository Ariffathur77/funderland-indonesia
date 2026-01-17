// lib/screens/content/transaksi/sales_detail_screen.dart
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
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

// ==========================
// WIB HELPERS (konsisten)
// ==========================
DateTime toWib(DateTime dt) {
  if (dt.isUtc) {
    return dt.toLocal().toWibAssumeLocal();
  }
  return dt.toWibAssumeLocal();
}

extension _WibExt on DateTime {
  DateTime toWibAssumeLocal() {
    final utc = isUtc ? this : toUtc();
    return utc.add(const Duration(hours: 7));
  }
}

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
  // RESPONSIVE
  // =========================
  bool _isDesktopLike(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);
    return device == DeviceSize.desktop || device == DeviceSize.tablet;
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
        // ignore
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = _isDesktopLike(context);

    return Scaffold(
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
    final isDesktop = _isDesktopLike(context);

    final tickets = tx.allTickets;
    final status = tx.paymentStatus;
    final total = tx.grandTotal;

    final d0 = tx.details.isNotEmpty ? tx.details.first : null;
    final se = d0?.saleEvent;

    final canShareQr = tickets.any((t) => t.qrCode.trim().isNotEmpty);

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
            orderId: (tx.orderId ?? tx.id).toString(),
            transactionDateText: _dateFmt.format(toWib(tx.transactionDate)),
            customerName: tx.displayCustomerName,
            customerPhone: tx.phoneNumber,
            cashierName: tx.displayCashierName,
            paymentStatus: status,
            paymentMethod: (tx.paymentMethod?.trim().isNotEmpty == true)
                ? tx.paymentMethod!.trim()
                : 'N/A',
          ),
          const SizedBox(height: 16),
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
          const SizedBox(height: 16),
          _cardQrOrInfo(context, isDesktop: isDesktop, tickets: tickets),
          const SizedBox(height: 16),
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
    final isDesktop = _isDesktopLike(context);

    final status = tx.paymentStatus;
    final total = tx.grandTotal ?? 0;

    final d0 = tx.details.isNotEmpty ? tx.details.first : null;
    final se = d0?.saleEvent;

    final tickets = tx.allTickets;
    final canShareQr = tickets.any((t) => t.qrCode.trim().isNotEmpty);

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
            orderId: (tx.orderId ?? tx.id),
            transactionDateText: _dateFmt.format(toWib(tx.transactionDate)),
            customerName: (tx.customerName ?? '-'),
            customerPhone: (tx.customerPhone ?? '-'),
            cashierName: (tx.cashierName ?? '-'),
            paymentStatus: status,
            paymentMethod: (tx.paymentMethod?.trim().isNotEmpty == true)
                ? tx.paymentMethod!.trim()
                : 'N/A',
          ),
          const SizedBox(height: 16),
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
          const SizedBox(height: 16),
          _cardQrOrInfo(context, isDesktop: isDesktop, tickets: tickets),
          const SizedBox(height: 12),
          Center(child: CachedNetworkImage(imageUrl: Gambar.logo, height: 40)),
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
            child: SizedBox(
              width: double.infinity, // ✅ full container
              child: child,
            ),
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
  // CARDS (FULL + RATA KIRI)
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
      width: double.infinity, // ✅ full width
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
            crossAxisAlignment: CrossAxisAlignment.start, // ✅ rata kiri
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

              // ✅ Desktop/Tablet: 2 kolom, semuanya rata kiri & full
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
                            customerName.isNotEmpty ? customerName : '-',
                          ),
                          _infoTile(
                            'No. HP Customer',
                            customerPhone.isNotEmpty ? customerPhone : '-',
                          ),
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
                      customerName.isNotEmpty ? customerName : '-',
                    ),
                    _infoTile(
                      'No. HP Customer',
                      customerPhone.isNotEmpty ? customerPhone : '-',
                    ),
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
      width: double.infinity, // ✅ full width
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
            crossAxisAlignment: CrossAxisAlignment.start, // ✅ rata kiri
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
                _infoTile('Harga Tiket', _currency.format(hargaTiket)),

              if (qtyUtama > 0 || qtyPendamping > 0) ...[
                _infoTile('Qty Tiket Utama', qtyUtama.toString()),
                _infoTile('Qty Pendamping', qtyPendamping.toString()),
              ],

              _infoTile('Total Harga', totalHargaText),
              _infoTile('Total Tiket', totalTiketText),
            ],
          ),
        ),
      ),
    );
  }

  // QR section atau info "QR belum tersedia"
  Widget _cardQrOrInfo(
    BuildContext context, {
    required bool isDesktop,
    required List<CustomerTicket> tickets,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final pad = switch (device) {
      DeviceSize.desktop => 22.0,
      DeviceSize.tablet => 20.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.mobileSmall => 14.0,
    };

    if (tickets.isEmpty) {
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

    return _cardQrSection(context, isDesktop: isDesktop, tickets: tickets);
  }

  Widget _cardQrSection(
    BuildContext context, {
    required bool isDesktop,
    required List<CustomerTicket> tickets,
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
                      'QR Code Tiket Masuk',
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
              _qrGrid(context: context, tickets: tickets),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // QR GRID
  // =========================================================
  Widget _qrGrid({
    required BuildContext context,
    required List<CustomerTicket> tickets,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final w = MediaQuery.of(context).size.width;

    int crossAxisCount = switch (device) {
      DeviceSize.desktop => 3,
      DeviceSize.tablet => 2,
      DeviceSize.mobileSmall => 1,
      DeviceSize.mobile => (w < 380 ? 1 : 2),
    };

    final mainAxisExtent = switch (device) {
      DeviceSize.desktop => 310.0,
      DeviceSize.tablet => 290.0,
      DeviceSize.mobileSmall => 360.0,
      DeviceSize.mobile => (crossAxisCount == 1 ? 360.0 : 300.0),
    };

    final spacing = switch (device) {
      DeviceSize.desktop => 18.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.mobile => 12.0,
      DeviceSize.mobileSmall => 12.0,
    };

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: spacing,
        mainAxisSpacing: spacing,
        mainAxisExtent: mainAxisExtent,
      ),
      itemCount: tickets.length,
      itemBuilder: (_, i) {
        final qrData = tickets[i].qrCode;
        final upper = qrData.toUpperCase();
        final isCompanion =
            upper.contains('COMPANION') || upper.contains('PENDAMPING');
        return _buildQRCard(
          context,
          qrData,
          isCompanion ? 'Pendamping' : 'Tiket',
        );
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

        final picData = await qrPainter.toImageData(320);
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
  // SHARE QR (Staff)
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

        final picData = await qrPainter.toImageData(320);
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
  // SMALL UI (ELEGAN, FULL, RATA KIRI)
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
          crossAxisAlignment: CrossAxisAlignment.start, // ✅ rata kiri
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
          crossAxisAlignment: CrossAxisAlignment.start, // ✅ rata kiri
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

  Widget _buildQRCard(BuildContext context, String qrData, String type) {
    final device = ResponsiveHelper.deviceSize(context);
    final isDesktopLike =
        device == DeviceSize.desktop || device == DeviceSize.tablet;

    final titleSize = switch (device) {
      DeviceSize.desktop => 14.0,
      DeviceSize.tablet => 13.5,
      DeviceSize.mobile => 13.0,
      DeviceSize.mobileSmall => 12.5,
    };

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
        ),
        padding: EdgeInsets.all(isDesktopLike ? 14 : 12),
        child: LayoutBuilder(
          builder: (context, c) {
            final maxQr = switch (device) {
              DeviceSize.desktop => 185.0,
              DeviceSize.tablet => 175.0,
              DeviceSize.mobile => 165.0,
              DeviceSize.mobileSmall => 165.0,
            };

            final available = c.maxWidth - 18;
            final qrSize = available.clamp(130.0, maxQr);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    type,
                    style: GoogleFonts.poppins(
                      fontSize: titleSize,
                      fontWeight: FontWeight.w800,
                      color: Colors.grey.shade900,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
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
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    qrData.trim().isEmpty ? '-' : qrData,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.left,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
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
}
