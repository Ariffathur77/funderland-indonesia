import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:timezone/timezone.dart' as tz;

class CustomerSalesDetailScreen extends StatefulWidget {
  // ignore: non_constant_identifier_names
  final CustomerTransaction Transaction;

  // ignore: non_constant_identifier_names
  const CustomerSalesDetailScreen({super.key, required this.Transaction});

  @override
  State<CustomerSalesDetailScreen> createState() =>
      _CustomerSalesDetailScreenState();
}

class _CustomerSalesDetailScreenState extends State<CustomerSalesDetailScreen> {
  @override
  void initState() {
    super.initState();
  }

  // Helper function to convert UTC to Jakarta time
  DateTime toJakartaTime(DateTime utcDate) {
    final jakarta = tz.getLocation('Asia/Jakarta');
    return tz.TZDateTime.from(utcDate, jakarta);
  }

  @override
  Widget build(BuildContext context) {
    // Get screen width to determine device type
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024; // Desktop breakpoint

    return Scaffold(
      appBar: !isDesktop
          ? AppBar(
              title: const Text('Detail Pembelian'),
              backgroundColor: Colors.blue.shade600,
              foregroundColor: Colors.white,
              elevation: 0,
              centerTitle: true,
            )
          : null, // Hide AppBar on desktop
      body: _buildCustomerDetailView(context, widget.Transaction),
    );
  }

  Widget _buildCustomerDetailView(
    BuildContext context,
    // ignore: non_constant_identifier_names
    CustomerTransaction Transaction,
  ) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');

    // Get screen width to determine device type
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024; // Desktop breakpoint

    if (isDesktop) {
      // Minimalist layout for desktop
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.grey.shade50, Colors.white, Colors.grey.shade50],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact Header
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.blue.shade500, Colors.blue.shade700],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        child: const Icon(
                          Icons.receipt_long,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Detail Pembelian Tiket',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'Order ID: ${Transaction.orderId}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                // ignore: deprecated_member_use
                                color: Colors.white.withOpacity(0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Two-column layout for desktop
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left Column - Transaction & Event Info
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        // Transaction Info
                        _buildCompactInfoCard('Informasi Transaksi', [
                          _buildCompactInfoRow(
                            'Tanggal',
                            dateFormatter.format(
                              toJakartaTime(Transaction.bookingDate),
                            ),
                          ),
                          _buildCompactInfoRow(
                            'Customer',
                            Transaction.displayCustomerName,
                          ),
                          _buildCompactInfoRow(
                            'Kasir',
                            Transaction.displayCashierName,
                          ),
                          _buildCompactInfoRow(
                            'Telepon',
                            Transaction.phoneNumber,
                          ),
                          _buildCompactInfoRow(
                            'Metode',
                            Transaction.paymentMethod ?? 'N/A',
                          ),
                          _buildCompactStatusRow(
                            'Status',
                            Transaction.paymentStatus,
                          ),
                        ]),

                        const SizedBox(height: 16),

                        // Event Info
                        _buildCompactInfoCard('Detail Event', [
                          _buildCompactInfoRow('Event', Transaction.eventName),
                          _buildCompactInfoRow(
                            'Harga',
                            Transaction.details.isNotEmpty &&
                                    Transaction
                                            .details
                                            .first
                                            .priceAtTransaction >
                                        0
                                ? currencyFormatter.format(
                                    Transaction
                                        .details
                                        .first
                                        .priceAtTransaction,
                                  )
                                : 'Gratis',
                          ),
                          _buildCompactInfoRow(
                            'Tiket',
                            '${Transaction.details.isNotEmpty ? Transaction.details.first.qty : 0} tiket',
                          ),
                          _buildCompactInfoRow(
                            'Pendamping',
                            '${Transaction.details.isNotEmpty ? Transaction.details.first.companionQty : 0} orang',
                          ),
                          _buildCompactInfoRow(
                            'Total',
                            currencyFormatter.format(Transaction.totalAmount),
                          ),
                        ]),
                      ],
                    ),
                  ),

                  const SizedBox(width: 24),

                  // Right Column - QR Codes
                  Expanded(
                    flex: 3,
                    child: _buildCustomerQRSection(Transaction),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Action Buttons
              _buildCustomerActionButtons(Transaction),
            ],
          ),
        ),
      );
    } else {
      // Original mobile layout
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.grey.shade50, Colors.white, Colors.grey.shade50],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header dengan design khusus customer
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue.shade500, Colors.blue.shade700],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      // ignore: deprecated_member_use
                      color: Colors.blue.shade200.withOpacity(0.5),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            // ignore: deprecated_member_use
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: const Icon(
                              Icons.receipt_long,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Detail Pembelian Tiket',
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Order ID: ${Transaction.orderId}',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  // ignore: deprecated_member_use
                                  color: Colors.white.withOpacity(0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Informasi Transaksi
              _buildCustomerInfoCard(
                'Informasi Transaksi',
                Icons.info_outline,
                [
                  _buildInfoRow(
                    'Tanggal Pembelian',
                    dateFormatter.format(
                      toJakartaTime(Transaction.bookingDate),
                    ),
                  ),
                  _buildInfoRow(
                    'Nama Customer',
                    Transaction.displayCustomerName,
                  ),
                  _buildInfoRow('Nomor Telepon', Transaction.phoneNumber),
                  _buildInfoRow('Nama Kasir', Transaction.displayCashierName),
                  _buildInfoRow(
                    'Total Pembayaran',
                    currencyFormatter.format(Transaction.totalAmount),
                  ),
                  _buildInfoRow(
                    'Metode Pembayaran',
                    Transaction.paymentMethod ?? 'N/A',
                  ),
                  _buildStatusRow(
                    'Status Pembayaran',
                    Transaction.paymentStatus,
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Detail Event
              _buildCustomerInfoCard('Detail Event', Icons.event, [
                _buildInfoRow('Nama Event', Transaction.eventName),
                _buildInfoRow(
                  'Deskripsi',
                  Transaction.details.isNotEmpty
                      ? Transaction.details.first.saleEvent.description
                      : 'Tidak ada deskripsi',
                ),
                _buildInfoRow(
                  'Harga Tiket',
                  Transaction.details.isNotEmpty &&
                          Transaction.details.first.priceAtTransaction > 0
                      ? currencyFormatter.format(
                          Transaction.details.first.priceAtTransaction,
                        )
                      : 'Gratis',
                ),
                _buildInfoRow(
                  'Jumlah Tiket',
                  '${Transaction.details.isNotEmpty ? Transaction.details.first.qty : 0} tiket',
                ),
                _buildInfoRow(
                  'Jumlah Pendamping',
                  '${Transaction.details.isNotEmpty ? Transaction.details.first.companionQty : 0} orang',
                ),
              ]),

              const SizedBox(height: 16),

              // QR Codes Section - khusus untuk customer
              _buildCustomerQRSection(Transaction),

              const SizedBox(height: 24),

              // Action Buttons - khusus customer
              _buildCustomerActionButtons(Transaction),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildCustomerInfoCard(
    String title,
    IconData icon,
    List<Widget> children,
  ) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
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
                      child: Icon(icon, color: Colors.blue.shade600, size: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  // ignore: non_constant_identifier_names
  Widget _buildCustomerQRSection(CustomerTransaction Transaction) {
    // Get screen width to determine device type
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024; // Desktop breakpoint

    // Adjust grid layout based on screen size
    final crossAxisCount = isDesktop
        ? 3
        : 2; // 3 columns for desktop, 2 for mobile/tablet
    final qrSize = isDesktop ? 60.0 : 80.0; // Smaller QR for desktop

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.blue.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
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
                        Icons.qr_code,
                        color: Colors.blue.shade600,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'QR Code Tiket Masuk',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Scan QR code di bawah ini saat masuk ke event',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1,
                ),
                itemCount: Transaction.ticketQRCodes.length,
                itemBuilder: (context, index) {
                  final qrData = Transaction.ticketQRCodes[index];
                  final isCompanion = qrData.contains('COMPANION');
                  return _buildCustomerQRCard(
                    qrData,
                    isCompanion
                        ? 'Pendamping ${index + 1}'
                        : 'Tiket ${index + 1}',
                    qrSize,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ignore: non_constant_identifier_names
  Widget _buildCustomerActionButtons(CustomerTransaction Transaction) {
    return Column(
      children: [
        // Logo untuk semua device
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
            'assets/images/logo-f.png', // Use the logo from assets
            height: 40,
            fit: BoxFit.contain,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
          ),
          const Text(': ', style: TextStyle(color: Colors.grey)),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow(String label, String status) {
    Color backgroundColor;
    Color textColor;
    switch (status.toLowerCase()) {
      case 'lunas':
      case 'paid':
      case 'sudah bayar':
      case 'berhasil':
      case 'success':
        backgroundColor = Colors.green.shade100;
        textColor = Colors.green.shade800;
        break;
      case 'pending':
      case 'diproses':
      case 'processing':
      case 'menunggu':
        backgroundColor = Colors.orange.shade100;
        textColor = Colors.orange.shade800;
        break;
      case 'batal':
      case 'cancelled':
      case 'gagal':
      case 'failed':
      case 'ditolak':
        backgroundColor = Colors.red.shade100;
        textColor = Colors.red.shade800;
        break;
      case 'expired':
      case 'kadaluarsa':
        backgroundColor = Colors.purple.shade100;
        textColor = Colors.purple.shade800;
        break;
      default:
        backgroundColor = Colors.grey.shade200;
        textColor = Colors.grey.shade800;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
          ),
          const Text(': ', style: TextStyle(color: Colors.grey)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              status,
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

  Widget _buildCustomerQRCard(
    String qrData,
    String type, [
    double qrSize = 80.0,
  ]) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.blue.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.blue.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              type,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.blue.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: QrImageView(
                data: qrData,
                version: QrVersions.auto,
                size: qrSize,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              qrData.split('_').last,
              style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[600]),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  void _showQRTicketsDialog(
    BuildContext context,
    // ignore: non_constant_identifier_names
    CustomerTransaction Transaction,
  ) {
    // Get screen width to determine device type for dialog sizing
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;

    // Adjust dialog layout based on screen size
    final dialogCrossAxisCount = isDesktop ? 3 : 2;
    final dialogQrSize = isDesktop ? 60.0 : 80.0;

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
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.white, Colors.blue.shade50],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.blue.shade500,
                              Colors.blue.shade700,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: const Icon(
                                Icons.qr_code,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'QR Code Tiket',
                                    style: GoogleFonts.poppins(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    Transaction.eventName,
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      // ignore: deprecated_member_use
                                      color: Colors.white.withOpacity(0.9),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Text(
                          'Order ID: ${Transaction.orderId}',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: dialogCrossAxisCount,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 1,
                        ),
                        itemCount: Transaction.ticketQRCodes.length,
                        itemBuilder: (context, index) {
                          final qrData = Transaction.ticketQRCodes[index];
                          final isCompanion = qrData.contains('COMPANION');
                          return _buildCustomerQRCard(
                            qrData,
                            isCompanion
                                ? 'Pendamping ${index + 1}'
                                : 'Tiket ${index + 1}',
                            dialogQrSize,
                          );
                        },
                      ),

                      const SizedBox(height: 20),

                      // Share Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _shareQRTicketsAsImages(Transaction);
                          },
                          icon: Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: const Icon(Icons.share),
                          ),
                          label: const Text('Bagikan ke WhatsApp'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Close Button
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
          ),
        );
      },
    );
  }

  // Compact widgets for desktop layout
  Widget _buildCompactInfoCard(String title, List<Widget> children) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade800,
                ),
              ),
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
          ),
          const Text(': ', style: TextStyle(color: Colors.grey)),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactStatusRow(String label, String status) {
    Color backgroundColor;
    Color textColor;
    switch (status.toLowerCase()) {
      case 'lunas':
      case 'paid':
      case 'sudah bayar':
      case 'berhasil':
      case 'success':
        backgroundColor = Colors.green.shade100;
        textColor = Colors.green.shade800;
        break;
      case 'pending':
      case 'diproses':
      case 'processing':
      case 'menunggu':
        backgroundColor = Colors.orange.shade100;
        textColor = Colors.orange.shade800;
        break;
      case 'batal':
      case 'cancelled':
      case 'gagal':
      case 'failed':
      case 'ditolak':
        backgroundColor = Colors.red.shade100;
        textColor = Colors.red.shade800;
        break;
      case 'expired':
      case 'kadaluarsa':
        backgroundColor = Colors.purple.shade100;
        textColor = Colors.purple.shade800;
        break;
      default:
        backgroundColor = Colors.grey.shade200;
        textColor = Colors.grey.shade800;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
          ),
          const Text(': ', style: TextStyle(color: Colors.grey)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              status,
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

  // ignore: non_constant_identifier_names
  Future<void> _shareQRTicketsAsImages(CustomerTransaction Transaction) async {
    try {
      // For desktop/web platforms, show QR codes in dialog instead of sharing
      // Check if we're on a platform that supports file operations
      bool isDesktopPlatform = false;
      try {
        isDesktopPlatform =
            Platform.isWindows || Platform.isLinux || Platform.isMacOS;
      } catch (e) {
        // If Platform check fails, assume it's a web/desktop environment
        isDesktopPlatform = true;
      }

      if (isDesktopPlatform) {
        // On desktop/web platforms, show QR codes in dialog instead of sharing
        _showQRTicketsDialog(context, Transaction);
        return;
      }

      List<XFile> qrImages = [];

      for (int i = 0; i < Transaction.ticketQRCodes.length; i++) {
        final qrData = Transaction.ticketQRCodes[i];
        final isCompanion = qrData.contains('COMPANION');

        // Create QR image bytes with higher resolution
        final qrPainter = QrPainter(
          data: qrData,
          version: QrVersions.auto,
          gapless: false,
        );

        // Use higher resolution for better quality
        final picData = await qrPainter.toImageData(300);
        if (picData != null) {
          final bytes = picData.buffer.asUint8List();
          // Save to temporary file first
          final tempDir = await path_provider.getTemporaryDirectory();
          final fileName =
              '${Transaction.orderId}_${isCompanion ? 'pendamping' : 'tiket'}_${i + 1}.png';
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
              '🎫 Tiket Event ${Transaction.eventName}\n📋 Order ID: ${Transaction.orderId}\n\nSilakan scan QR code untuk masuk ke event.',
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
        // Show error message
        ScaffoldMessenger.of(
          // ignore: use_build_context_synchronously
          context,
        ).showSnackBar(const SnackBar(content: Text('Gagal membuat QR code')));
      }
    } catch (e) {
      // Fallback: show QR codes in dialog if sharing fails
      if (e.toString().contains('path_provider') ||
          e.toString().contains('MissingPluginException')) {
        // ignore: use_build_context_synchronously
        _showQRTicketsDialog(context, Transaction);
      } else {
        // ignore: use_build_context_synchronously
        _showQRTicketsDialog(context, Transaction);
      }
    }
  }
}
