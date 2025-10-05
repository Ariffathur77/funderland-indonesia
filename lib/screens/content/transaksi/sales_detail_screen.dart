import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/sales_event.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';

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
    print('SalesDetailScreen: Loading sales detail for ID: ${widget.salesId}');

    // Get logged-in user information
    final authState = context.read<AuthBloc>().state;
    String? cashierName;
    String? customerPhone;

    if (authState is AuthAuthenticated) {
      cashierName = authState.user.name;
      customerPhone = authState.user.phone;
      print(
        'SalesDetailScreen: Using logged-in user - Name: $cashierName, Phone: $customerPhone',
      );
    }

    // Load sales detail when screen opens
    context.read<SalesHistoryBloc>().add(
      LoadSalesDetail(
        salesId: widget.salesId,
        cashierName: cashierName,
        customerPhone: customerPhone,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Penjualan'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: BlocListener<SalesHistoryBloc, SalesHistoryState>(
        listener: (context, state) {
          if (state is PrintSuccess) {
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
          } else if (state is ShareSuccess) {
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
          } else if (state is SalesHistoryError) {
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
        child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
          builder: (context, state) {
            print('SalesDetailScreen: Current state: ${state.runtimeType}');
            if (state is SalesDetailLoaded) {
              print(
                'SalesDetailScreen: Showing detail view for: ${state.salesEvent.orderId}',
              );
              return _buildDetailView(context, state.salesEvent);
            }

            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }

  Widget _buildDetailView(BuildContext context, SalesEvent salesEvent) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Information
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Informasi Transaksi',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildInfoRow(
                    'Tanggal Transaksi',
                    dateFormatter.format(salesEvent.bookingDate),
                  ),
                  _buildInfoRow('Kasir', salesEvent.cashierName),
                  _buildInfoRow(
                    'Total Harga',
                    currencyFormatter.format(salesEvent.totalAmount),
                  ),
                  _buildInfoRow('Status Pembayaran', salesEvent.paymentStatus),
                  _buildInfoRow('Nomor Telepon', salesEvent.customerPhone),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Event Details
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detail Event',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildInfoRow('Nama Event', salesEvent.eventName),
                  _buildInfoRow(
                    'Harga Tiket',
                    salesEvent.event.ticketPrice > 0
                        ? currencyFormatter.format(salesEvent.event.ticketPrice)
                        : 'Rp 0',
                  ),
                  _buildInfoRow(
                    'Harga Pendamping',
                    salesEvent.event.companionTicketPrice > 0
                        ? currencyFormatter.format(
                            salesEvent.event.companionTicketPrice,
                          )
                        : 'Rp 0',
                  ),
                  _buildInfoRow(
                    'Qty Tiket',
                    salesEvent.ticketQuantity.toString(),
                  ),
                  _buildInfoRow(
                    'Qty Pendamping',
                    salesEvent.companionQuantity.toString(),
                  ),
                  _buildInfoRow(
                    'Total Harga',
                    currencyFormatter.format(salesEvent.totalAmount),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // QR Codes Section
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'QR Code Tiket Masuk',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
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
                    itemCount: salesEvent.ticketQRCodes.length,
                    itemBuilder: (context, index) {
                      final qrData = salesEvent.ticketQRCodes[index];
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

          const SizedBox(height: 24),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    context.read<SalesHistoryBloc>().add(
                      PrintTickets(salesId: salesEvent.id),
                    );
                  },
                  icon: const Icon(Icons.print),
                  label: const Text('Print Semua Tiket'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    context.read<SalesHistoryBloc>().add(
                      ShareTicketsViaWhatsApp(
                        salesId: salesEvent.id,
                        phoneNumber: salesEvent.phoneNumber,
                      ),
                    );
                  },
                  icon: const Icon(Icons.share),
                  label: const Text('Kirim via WhatsApp'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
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
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQRCard(String qrData, String type) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              type,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            QrImageView(data: qrData, version: QrVersions.auto, size: 80.0),
            const SizedBox(height: 4),
            Text(
              qrData.split('_').last,
              style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
