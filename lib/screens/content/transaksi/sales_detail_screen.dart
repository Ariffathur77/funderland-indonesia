import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:shimmer/shimmer.dart';

class SalesDetailScreen extends StatefulWidget {
  final String salesId;

  const SalesDetailScreen({super.key, required this.salesId});

  @override
  State<SalesDetailScreen> createState() => _SalesDetailScreenState();
}

class _SalesDetailScreenState extends State<SalesDetailScreen> {
  @override
  void initState() {
    super.initState();
    // Check which bloc to use based on authentication
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      // Admin/Superadmin - use SalesHistoryBloc
      context.read<SalesHistoryBloc>().add(
        LoadSalesDetail(salesId: widget.salesId),
      );
    } else {
      // Customer - use CustomerSalesHistoryBloc
      context.read<CustomerSalesHistoryBloc>().add(
        LoadCustomerSalesDetail(salesId: widget.salesId),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get screen size for responsive design
    return Scaffold(
      appBar: null, // Hide AppBar completely for all screen sizes
      body: BlocListener<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
        listener: (context, state) {
          if (state is CustomerDownloadSuccess) {
            if (state.transaction != null) {
              // Show QR codes dialog instead of just snackbar
              _showQRTicketsDialog(
                context,
                _convertCustomerTransactionToTransaction(state.transaction!),
              );
            } else {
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
            }
          } else if (state is CustomerSalesHistoryError) {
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
        child: BlocBuilder<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
          builder: (context, state) {
            if (state is CustomerSalesDetailLoaded) {
              return _buildDetailView(
                context,
                _convertCustomerTransactionToTransaction(state.transaction),
              );
            }

            // Also check for SalesHistoryBloc states for admin/superadmin
            return BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
              builder: (context, salesState) {
                if (salesState is SalesDetailLoaded) {
                  return _buildDetailView(context, salesState.transaction);
                } else if (salesState is SalesHistoryError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 64,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Error: ${salesState.message}',
                          style: const TextStyle(fontSize: 16),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        // Replace back button with logo
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                // ignore: deprecated_member_use
                                color: Colors.grey.withOpacity(0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            Gambar.bg, // Use the logo from assets
                            height: 40,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return const Center(child: CircularProgressIndicator());
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildDetailView(BuildContext context, Transaction transaction) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');

    // Get screen size for responsive design
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;
    final isTablet = screenWidth >= 768 && screenWidth < 1024;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.grey.shade50, Colors.white, Colors.grey.shade50],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isDesktop ? 32.0 : 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Information
            Card(
              elevation: isDesktop ? 4 : 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
              ),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.white, Colors.grey.shade50],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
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
                            child: Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Icon(
                                Icons.receipt_long,
                                color: Colors.blue.shade600,
                                size: isDesktop ? 24 : 20,
                              ),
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
                        // Desktop/Tablet: Two-column layout
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  _buildInfoRow(
                                    'Order ID',
                                    transaction.orderId ?? '',
                                  ),
                                  _buildInfoRow(
                                    'Tanggal Transaksi',
                                    dateFormatter.format(
                                      transaction.transactionDate,
                                    ),
                                  ),
                                  _buildInfoRow(
                                    'Nama Customer',
                                    transaction.customerName ?? '',
                                  ),
                                  _buildInfoRow(
                                    'No. HP Customer',
                                    transaction.customerPhone ?? '',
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
                                    transaction.cashierName ?? '',
                                  ),
                                  _buildInfoRowWithWidget(
                                    'Status Pembayaran',
                                    _buildPaymentStatusBadge(
                                      transaction.paymentStatus,
                                    ),
                                  ),
                                  _buildInfoRow(
                                    'Metode Pembayaran',
                                    transaction.paymentMethod?.isNotEmpty ==
                                            true
                                        ? transaction.paymentMethod!
                                        : 'N/A',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else
                        // Mobile: Single column
                        Column(
                          children: [
                            _buildInfoRow(
                              'Order ID',
                              transaction.orderId ?? '',
                            ),
                            _buildInfoRow(
                              'Tanggal Transaksi',
                              dateFormatter.format(transaction.transactionDate),
                            ),
                            _buildInfoRow(
                              'Nama Customer',
                              transaction.customerName ?? '',
                            ),
                            _buildInfoRow(
                              'No. HP Customer',
                              transaction.customerPhone ?? '',
                            ),
                            _buildInfoRow(
                              'Nama Kasir',
                              transaction.cashierName ?? '',
                            ),
                            _buildInfoRowWithWidget(
                              'Status Pembayaran',
                              _buildPaymentStatusBadge(
                                transaction.paymentStatus,
                              ),
                            ),
                            _buildInfoRow(
                              'Metode Pembayaran',
                              transaction.paymentMethod?.isNotEmpty == true
                                  ? transaction.paymentMethod!
                                  : 'Metode tidak tersedia',
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Event Details
            Card(
              elevation: isDesktop ? 4 : 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
              ),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.white, Colors.grey.shade50],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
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
                            child: Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Icon(
                                Icons.event,
                                color: Colors.green.shade600,
                                size: isDesktop ? 24 : 20,
                              ),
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
                      if (isDesktop || isTablet)
                        // Desktop/Tablet: Two-column layout
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  _buildInfoRow(
                                    'Nama Event',
                                    transaction.details.isNotEmpty
                                        ? transaction
                                              .details
                                              .first
                                              .saleEvent
                                              .name
                                        : 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Harga Tiket',
                                    transaction.details.isNotEmpty &&
                                            transaction
                                                    .details
                                                    .first
                                                    .priceAtTransaction >
                                                0
                                        ? currencyFormatter.format(
                                            transaction
                                                .details
                                                .first
                                                .priceAtTransaction
                                                .toDouble(),
                                          )
                                        : 'Rp 0',
                                  ),
                                  _buildInfoRow(
                                    'Harga Pendamping',
                                    transaction.details.isNotEmpty &&
                                            transaction
                                                    .details
                                                    .first
                                                    .companionQty >
                                                0
                                        ? currencyFormatter.format(
                                            transaction
                                                .details
                                                .first
                                                .priceAtTransaction
                                                .toDouble(),
                                          )
                                        : 'Rp 0',
                                  ),
                                  _buildInfoRow(
                                    'Qty Tiket',
                                    transaction.details.isNotEmpty
                                        ? transaction.details.first.qty
                                              .toString()
                                        : '0',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 32),
                            Expanded(
                              child: Column(
                                children: [
                                  _buildInfoRow(
                                    'Qty Pendamping',
                                    transaction.details.isNotEmpty
                                        ? transaction.details.first.companionQty
                                              .toString()
                                        : '0',
                                  ),
                                  _buildInfoRow(
                                    'Total Tiket',
                                    transaction.details.isNotEmpty
                                        ? (transaction.details.first.qty +
                                                  transaction
                                                      .details
                                                      .first
                                                      .companionQty)
                                              .toString()
                                        : '0',
                                  ),
                                  _buildInfoRow(
                                    'Total Harga',
                                    currencyFormatter.format(
                                      transaction.grandTotal.toDouble(),
                                    ),
                                    isStrikethrough:
                                        !(transaction.paymentStatus
                                                    .toLowerCase() ==
                                                'lunas' ||
                                            transaction.paymentStatus
                                                    .toLowerCase() ==
                                                'paid' ||
                                            transaction.paymentStatus
                                                    .toLowerCase() ==
                                                'sudah bayar'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else
                        // Mobile: Single column
                        Column(
                          children: [
                            _buildInfoRow(
                              'Nama Event',
                              transaction.details.isNotEmpty
                                  ? transaction.details.first.saleEvent.name
                                  : 'N/A',
                            ),
                            _buildInfoRow(
                              'Harga Tiket',
                              transaction.details.isNotEmpty &&
                                      transaction
                                              .details
                                              .first
                                              .priceAtTransaction >
                                          0
                                  ? currencyFormatter.format(
                                      transaction
                                          .details
                                          .first
                                          .priceAtTransaction
                                          .toDouble(),
                                    )
                                  : 'Rp 0',
                            ),
                            _buildInfoRow(
                              'Harga Pendamping',
                              transaction.details.isNotEmpty &&
                                      transaction.details.first.companionQty > 0
                                  ? currencyFormatter.format(
                                      transaction
                                          .details
                                          .first
                                          .priceAtTransaction
                                          .toDouble(),
                                    )
                                  : 'Rp 0',
                            ),
                            _buildInfoRow(
                              'Qty Tiket',
                              transaction.details.isNotEmpty
                                  ? transaction.details.first.qty.toString()
                                  : '0',
                            ),
                            _buildInfoRow(
                              'Qty Pendamping',
                              transaction.details.isNotEmpty
                                  ? transaction.details.first.companionQty
                                        .toString()
                                  : '0',
                            ),
                            _buildInfoRow(
                              'Total Tiket',
                              transaction.details.isNotEmpty
                                  ? (transaction.details.first.qty +
                                            transaction
                                                .details
                                                .first
                                                .companionQty)
                                        .toString()
                                  : '0',
                            ),
                            _buildInfoRow(
                              'Total Harga',
                              currencyFormatter.format(
                                transaction.grandTotal.toDouble(),
                              ),
                              isStrikethrough:
                                  !(transaction.paymentStatus.toLowerCase() ==
                                          'lunas' ||
                                      transaction.paymentStatus.toLowerCase() ==
                                          'paid' ||
                                      transaction.paymentStatus.toLowerCase() ==
                                          'sudah bayar'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // QR Codes Section
            Card(
              elevation: isDesktop ? 4 : 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
              ),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.white, Colors.blue.shade50],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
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
                            child: Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Icon(
                                Icons.qr_code,
                                color: Colors.purple.shade600,
                                size: isDesktop ? 24 : 20,
                              ),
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
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isDesktop ? 3 : (isTablet ? 2 : 2),
                          crossAxisSpacing: isDesktop ? 20 : 16,
                          mainAxisSpacing: isDesktop ? 20 : 16,
                          childAspectRatio: 1,
                        ),
                        itemCount:
                            transaction.details.isNotEmpty &&
                                transaction.details.first.tickets != null
                            ? transaction.details.first.tickets!.length
                            : 0,
                        itemBuilder: (context, index) {
                          final tickets = transaction.details.first.tickets;
                          final qrData = tickets != null && tickets.isNotEmpty
                              ? tickets[index].qrCode
                              : '';
                          final isCompanion = qrData.contains('COMPANION');
                          return _buildQRCard(
                            qrData,
                            isCompanion ? 'Pendamping' : 'Tiket',
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Action Buttons - Only show WhatsApp button if payment is completed
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 32 : 0,
                vertical: isDesktop ? 16 : 0,
              ),
              child: Column(
                children: [
                  if (transaction.paymentStatus.toLowerCase() == 'lunas' ||
                      transaction.paymentStatus.toLowerCase() == 'paid' ||
                      transaction.paymentStatus.toLowerCase() == 'sudah bayar')
                    ElevatedButton.icon(
                      onPressed: () async {
                        try {
                          // Use the same endpoint as automatic booking: /send-qr-only
                          final apiClient = context.read<ApiClient>();
                          final qrData = transaction.orderId ?? '';

                          await apiClient.sendWhatsAppQR(
                            phoneNumber: transaction.customerPhone ?? '',
                            qrData: qrData,
                            eventName: transaction.details.isNotEmpty
                                ? transaction.details.first.saleEvent.name
                                : 'Event',
                          );

                          if (mounted) {
                            // ignore: use_build_context_synchronously
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  '✅ QR Code berhasil dikirim ke WhatsApp',
                                ),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            // ignore: use_build_context_synchronously
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('❌ Gagal kirim QR Code: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                      icon: Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        child: Icon(Icons.send, size: isDesktop ? 24 : 20),
                      ),
                      label: Text(
                        'Kirim QR Code ke WhatsApp',
                        style: TextStyle(
                          fontSize: isDesktop ? 16 : 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(
                          vertical: isDesktop ? 16 : 12,
                        ),
                        minimumSize: Size(double.infinity, isDesktop ? 56 : 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            isDesktop ? 12 : 8,
                          ),
                        ),
                        elevation: isDesktop ? 4 : 2,
                      ),
                    ),

                  // Show back button only on mobile
                  Padding(
                    padding: const EdgeInsets.only(top: 16.0),
                    child: SizedBox(
                      width: double.infinity,
                      height: 30,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Shimmer.fromColors(
                          baseColor: Colors.grey[300]!,
                          highlightColor: Colors.grey[100]!,
                          child: const Icon(Icons.arrow_back),
                        ),
                        label: const Text('Kembali'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey.shade600,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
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

  Widget _buildInfoRowWithWidget(String label, Widget widget) {
    // Get screen size for responsive design
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;
    final isTablet = screenWidth >= 768 && screenWidth < 1024;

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
                letterSpacing: 0.3,
              ),
            ),
          ),
          Container(
            width: 2,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.blue.shade200,
              borderRadius: BorderRadius.circular(1),
            ),
            margin: const EdgeInsets.symmetric(horizontal: 16.0),
          ),
          Expanded(child: widget),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value, {
    bool isStrikethrough = false,
  }) {
    // Get screen size for responsive design
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;
    final isTablet = screenWidth >= 768 && screenWidth < 1024;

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
                letterSpacing: 0.3,
              ),
            ),
          ),
          Container(
            width: 2,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.blue.shade200,
              borderRadius: BorderRadius.circular(1),
            ),
            margin: const EdgeInsets.symmetric(horizontal: 16.0),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
                height: 1.4,
                letterSpacing: 0.2,
                decoration: isStrikethrough ? TextDecoration.lineThrough : null,
                decorationColor: Colors.red,
                decorationThickness: 2,
              ),
              textAlign: TextAlign.left,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQRCard(String qrData, String type) {
    // Get screen size for responsive design
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;
    final isTablet = screenWidth >= 768 && screenWidth < 1024;

    final cardSize = isDesktop ? 140.0 : (isTablet ? 120.0 : 100.0);
    final qrSize = isDesktop ? 90.0 : (isTablet ? 80.0 : 70.0);

    return Card(
      elevation: isDesktop ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isDesktop ? 12 : 8),
      ),
      child: Container(
        width: cardSize,
        height: cardSize + 20,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(isDesktop ? 12 : 8),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Padding(
          padding: EdgeInsets.all(isDesktop ? 12.0 : 8.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      // ignore: deprecated_member_use
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  size: qrSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _shareQRTicketsAsImages(Transaction transaction) async {
    try {
      List<XFile> qrImages = [];

      final tickets =
          transaction.details.isNotEmpty &&
              transaction.details.first.tickets != null
          ? transaction.details.first.tickets!
          : [];

      for (int i = 0; i < tickets.length; i++) {
        final qrData = tickets[i].qrCode;
        final isCompanion = qrData.contains('COMPANION');

        // Create QR image bytes with higher resolution and proper settings
        final qrPainter = QrPainter(
          data: qrData,
          version: QrVersions.auto,
          gapless: false,
          // ignore: deprecated_member_use
          color: const Color(0xFF000000), // Black color
          // ignore: deprecated_member_use
          emptyColor: const Color(0xFFFFFFFF), // White background
        );

        // Use higher resolution for better quality
        final picData = await qrPainter.toImageData(300);
        if (picData != null) {
          final bytes = picData.buffer.asUint8List();
          // Save to temporary file first
          final tempDir = await path_provider.getTemporaryDirectory();
          final fileName =
              '${transaction.orderId}_${isCompanion ? 'pendamping' : 'tiket'}_${i + 1}.png';
          final filePath = '${tempDir.path}/$fileName';
          final file = File(filePath);
          await file.writeAsBytes(bytes);

          qrImages.add(XFile(filePath, mimeType: 'image/png'));
        }
      }

      if (qrImages.isNotEmpty) {
        // Share all images at once with descriptive text
        await Share.shareXFiles(
          qrImages,
          text:
              '🎫 Tiket Event ${transaction.details.isNotEmpty ? transaction.details.first.saleEvent.name : "Event"}\n📋 Order ID: ${transaction.orderId}\n\nSilakan scan QR code untuk masuk ke event.',
          subject: 'QR Code Tiket Event',
        );

        // Clean up temp files
        for (final image in qrImages) {
          try {
            await File(image.path).delete();
            // ignore: empty_catches
          } catch (e) {}
        }
      } else {
        // ignore: use_build_context_synchronously
        _showQRTicketsDialog(context, transaction);
      }
    } catch (e) {
      // ignore: use_build_context_synchronously
      _showQRTicketsDialog(context, transaction);
    }
  }

  Widget _buildPaymentStatusBadge(String status) {
    Color backgroundColor;
    Color textColor;
    IconData? icon;
    String displayText;

    switch (status.toLowerCase()) {
      case 'lunas':
      case 'paid':
      case 'sudah bayar':
        backgroundColor = const Color(0xFFE8F5E8); // Light green background
        textColor = const Color(0xFF2E7D32); // Dark green text
        icon = Icons.check_circle;
        displayText = 'Lunas';
        break;
      case 'pending':
      case 'menunggu':
      case 'belum bayar':
        backgroundColor = const Color(0xFFFFF3E0); // Light orange background
        textColor = const Color(0xFFEF6C00); // Dark orange text
        icon = Icons.schedule;
        displayText = 'Pending';
        break;
      case 'batal':
      case 'cancelled':
      case 'dibatalkan':
        backgroundColor = const Color(0xFFFFEBEE); // Light red background
        textColor = const Color(0xFFC62828); // Dark red text
        icon = Icons.cancel;
        displayText = 'Batal';
        break;
      case 'processing':
      case 'diproses':
        backgroundColor = const Color(0xFFE3F2FD); // Light blue background
        textColor = const Color(0xFF1565C0); // Dark blue text
        icon = Icons.hourglass_empty;
        displayText = 'Diproses';
        break;
      case 'failed':
      case 'gagal':
        backgroundColor = const Color(0xFFFCE4EC); // Light pink background
        textColor = const Color(0xFFAD1457); // Dark pink text
        icon = Icons.error;
        displayText = 'Gagal';
        break;
      default:
        backgroundColor = const Color(0xFFF5F5F5); // Light grey background
        textColor = const Color(0xFF616161); // Dark grey text
        icon = Icons.help_outline;
        displayText = status.isNotEmpty ? status : 'Tidak Diketahui';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        // ignore: deprecated_member_use
        border: Border.all(color: textColor.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: textColor.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...[
            Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: Icon(icon, size: 16, color: textColor),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            displayText,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: textColor,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Transaction _convertCustomerTransactionToTransaction(
    CustomerTransaction customerTransaction,
  ) {
    return Transaction(
      id: customerTransaction.id,
      transactionDate: customerTransaction.transactionDate,
      customerName: customerTransaction.displayCustomerName,
      grandTotal: customerTransaction.grandTotal,
      paymentStatus: customerTransaction.paymentStatus,
      paymentMethod: customerTransaction.paymentMethod,
      customerPhone: customerTransaction.customerPhone,
      cashierName: customerTransaction.cashierName,
      createdAt: customerTransaction.createdAt,
      updatedAt: customerTransaction.updatedAt,
      details: customerTransaction.details
          .map(
            (detail) => TransactionDetail(
              id: detail.id,
              saleEvent: SaleEvent(
                id: detail.saleEvent.id,
                name: detail.saleEvent.name,
                price: detail.saleEvent.price,
                description: detail.saleEvent.description,
                createdAt: detail.saleEvent.createdAt,
                updatedAt: detail.saleEvent.updatedAt,
              ),
              qty: detail.qty,
              companionQty: detail.companionQty,
              priceAtTransaction: detail.priceAtTransaction,
              total: detail.total,
              tickets: detail.tickets
                  ?.map(
                    (ticket) => Ticket(
                      id: ticket.id,
                      qrCode: ticket.qrCode,
                      status: ticket.status,
                    ),
                  )
                  .toList(),
            ),
          )
          .toList(),
      orderId: customerTransaction.orderId,
    );
  }

  void _showQRTicketsDialog(BuildContext context, Transaction transaction) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
              maxWidth: MediaQuery.of(context).size.width * 0.9,
            ),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      transaction.details.isNotEmpty
                          ? transaction.details.first.saleEvent.name
                          : 'Event',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                            childAspectRatio: 1,
                          ),
                      itemCount:
                          transaction.details.isNotEmpty &&
                              transaction.details.first.tickets != null
                          ? transaction.details.first.tickets!.length
                          : 0,
                      itemBuilder: (context, index) {
                        final tickets = transaction.details.first.tickets;
                        final qrData = tickets != null && tickets.isNotEmpty
                            ? tickets[index].qrCode
                            : '';
                        final isCompanion = qrData.contains('COMPANION');
                        return _buildQRCard(
                          qrData,
                          isCompanion ? 'Pendamping' : 'Tiket',
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _shareQRTicketsAsImages(transaction);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Bagikan QR Code ke WhatsApp',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          'Tutup',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w500,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
