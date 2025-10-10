// lib/screens/content/laporan/laporan_per_shift_content.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/sales_event.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';

class LaporanPerShiftContent extends StatefulWidget {
  const LaporanPerShiftContent({super.key});

  @override
  State<LaporanPerShiftContent> createState() => _LaporanPerShiftContentState();
}

class _LaporanPerShiftContentState extends State<LaporanPerShiftContent> {
  // State variables untuk menyimpan nilai dari form
  bool _includeKasir = false;
  bool _includeLokasi = false;
  String? _selectedKasir;
  String? _selectedLokasi;
  String _selectedFormat = 'PDF';
  DateTime? _startDate;
  DateTime? _endDate;

  // Real data from API
  List<dynamic> _users = [];
  List<dynamic> _locations = [];
  bool _isLoading = false;

  // Helper untuk format tanggal & waktu
  String formatDateTime(DateTime? dt) {
    if (dt == null) return 'Belum dipilih';
    // Ensure consistent Jakarta timezone display
    final jakartaTime = dt.toLocal();
    return DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(jakartaTime);
  }

  @override
  void initState() {
    super.initState();
    _loadUsersAndLocations();
  }

  Future<void> _loadUsersAndLocations() async {
    setState(() {});

    try {
      // Load users
      final userRepository = context.read<UserRepository>();
      final users = await userRepository.getUsers();
      _users = users;

      // Load locations
      final locationRepository = context.read<EventLocationRepository>();
      final locations = await locationRepository.getEventLocations();
      _locations = locations;
    } catch (e) {
      print('Error loading users and locations: $e');
      // Keep empty lists on error
    } finally {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (state is SalesHistoryLoaded) {
          print(
            'LaporanPerShift: Loaded ${state.salesEvents.length} sales events',
          );
          setState(() {});
        } else if (state is SalesHistoryError) {
          print(
            'LaporanPerShift: Error loading sales history: ${state.message}',
          );
        }
      },
      child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
        builder: (context, state) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth > 900;

              Widget content = SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Laporan Penjualan Per Shift',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Filter Atas (Kasir & Lokasi)
                    isDesktop
                        ? _buildDesktopOptionalFilters()
                        : _buildMobileOptionalFilters(),

                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 24),

                    // Filter Bawah (Format & Waktu Shift)
                    _buildFormatAndShiftTimeFilters(isDesktop),

                    const SizedBox(height: 32),

                    // Tombol Aksi Utama
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : const Icon(Icons.download_for_offline_outlined),
                        label: Text(
                          _isLoading ? 'Memuat...' : 'Download Laporan',
                        ),
                        onPressed:
                            (_isLoading ||
                                _startDate == null ||
                                _endDate == null)
                            ? null
                            : _generateReport,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          textStyle: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );

              if (isDesktop) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: content,
                    ),
                  ),
                );
              }

              return content;
            },
          );
        },
      ),
    );
  }

  void _generateReport() async {
    // Validate that date range is selected
    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Silakan pilih waktu mulai dan selesai shift terlebih dahulu',
          ),
        ),
      );
      return;
    }

    // Show loading
    setState(() {
      _isLoading = true;
    });

    try {
      // Load data directly from repository with date filters
      final bookingRepository = context.read<BookingRepository>();

      // Convert Jakarta time to UTC for API call
      final startUtc = _startDate!.toUtc();
      final endUtc = _endDate!.toUtc();

      print('LaporanPerShift: Loading data from repository with date range:');
      print('Start (Jakarta): $_startDate → Start (UTC): $startUtc');
      print('End (Jakarta): $_endDate → End (UTC): $endUtc');

      // Load data directly from repository
      final salesEvents = await bookingRepository.getSalesEvents(
        startDate: startUtc,
        endDate: endUtc,
      );

      print(
        'LaporanPerShift: Loaded ${salesEvents.length} transactions from repository',
      );

      List<SalesEvent> filteredData = salesEvents;

      // Apply additional filters (cashier and location)
      if (_includeKasir && _selectedKasir != null) {
        filteredData = filteredData
            .where((event) => event.cashierName == _selectedKasir)
            .toList();
        print(
          'LaporanPerShift: After cashier filter: ${filteredData.length} transactions',
        );
      }

      if (_includeLokasi && _selectedLokasi != null) {
        filteredData = filteredData
            .where((event) => event.event.location.name == _selectedLokasi)
            .toList();
        print(
          'LaporanPerShift: After location filter: ${filteredData.length} transactions',
        );
      }

      if (filteredData.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data yang sesuai dengan filter'),
          ),
        );
        return;
      }

      // Calculate summary statistics
      final totalTransactions = filteredData.length;
      final totalRevenue = filteredData.fold<double>(
        0,
        (sum, event) => sum + event.totalAmount,
      );
      final totalTickets = filteredData.fold<int>(
        0,
        (sum, event) => sum + event.ticketQuantity + event.companionQuantity,
      );

      // Generate report based on format
      if (_selectedFormat == 'PDF') {
        _generatePDFReport(
          filteredData,
          totalTransactions,
          totalRevenue,
          totalTickets,
        );
      } else {
        _generateExcelReport(
          filteredData,
          totalTransactions,
          totalRevenue,
          totalTickets,
        );
      }
    } catch (e) {
      print('LaporanPerShift: Error generating report: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _generatePDFReport(
    List<SalesEvent> data,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
  ) async {
    try {
      final pdf = pw.Document();

      // Calculate additional statistics
      final totalRegularTickets = data.fold<int>(
        0,
        (sum, event) => sum + event.ticketQuantity,
      );
      final totalCompanionTickets = data.fold<int>(
        0,
        (sum, event) => sum + event.companionQuantity,
      );

      // Payment method breakdown
      final paymentBreakdown = <String, Map<String, dynamic>>{};
      for (final event in data) {
        final method = event.paymentMethod;
        if (method.isEmpty || method == 'N/A') continue;
        if (!paymentBreakdown.containsKey(method)) {
          paymentBreakdown[method] = {'count': 0, 'amount': 0.0, 'tickets': 0};
        }
        paymentBreakdown[method]!['count'] += 1;
        paymentBreakdown[method]!['amount'] += event.totalAmount;
        paymentBreakdown[method]!['tickets'] += event.totalTickets;
      }

      // Get unique info for header
      final uniqueCashiers = data.map((e) => e.cashierName).toSet();
      final uniqueEvents = data.map((e) => e.eventName).toSet();
      final uniqueLocations = data.map((e) => e.event.location.name).toSet();

      final cashierInfo = uniqueCashiers.length == 1
          ? uniqueCashiers.first
          : 'Multiple Cashiers';
      final eventInfo = uniqueEvents.length == 1
          ? uniqueEvents.first
          : 'Multiple Events';
      final locationInfo = uniqueLocations.length == 1
          ? uniqueLocations.first
          : 'Multiple Locations';

      final currencyFormatter = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      );

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header
                pw.Center(
                  child: pw.Text(
                    'LAPORAN PENJUALAN PER SHIFT',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Center(
                  child: pw.Text(
                    'Funderland Indonesia',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
                pw.SizedBox(height: 20),

                // Shift Information
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400),
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'INFORMASI SHIFT',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      if (_includeKasir) ...[
                        pw.Text(
                          'Kasir: $cashierInfo',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ],
                      if (_includeLokasi) ...[
                        pw.Text(
                          'Lokasi: $locationInfo',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ],
                      pw.Text(
                        'Event: $eventInfo',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      pw.Text(
                        'Periode Shift: ${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(_startDate!)} - ${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(_endDate!)}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      pw.Text(
                        'Tanggal Export: ${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(DateTime.now())}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 15),

                // Summary Statistics
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'RINGKASAN PENJUALAN',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'Total Transaksi:',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          pw.Text(
                            '$totalTransactions',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'Total Tiket:',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          pw.Text(
                            '$totalTickets (${totalRegularTickets} utama + ${totalCompanionTickets} pendamping)',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'Total Pendapatan:',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          pw.Text(
                            currencyFormatter.format(totalRevenue),
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 15),

                // Payment Method Breakdown
                if (paymentBreakdown.isNotEmpty) ...[
                  pw.Text(
                    'BREAKDOWN METODE PEMBAYARAN',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Table(
                    border: pw.TableBorder.all(),
                    columnWidths: {
                      0: const pw.FlexColumnWidth(3),
                      1: const pw.FlexColumnWidth(1),
                      2: const pw.FlexColumnWidth(2),
                      3: const pw.FlexColumnWidth(2),
                    },
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(
                          color: PdfColors.grey300,
                        ),
                        children: [
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              'Metode',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              'Jumlah',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              'Tiket',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              'Total',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                      ...paymentBreakdown.entries.map((entry) {
                        final method = entry.key;
                        final stats = entry.value;
                        String displayMethod = method;
                        switch (displayMethod.toLowerCase()) {
                          case 'credit_card':
                            displayMethod = 'Credit Card';
                            break;
                          case 'gopay':
                            displayMethod = 'GoPay';
                            break;
                          case 'qris':
                            displayMethod = 'QRIS';
                            break;
                          case 'midtrans':
                            displayMethod = 'Pending Payment';
                            break;
                          case 'bank_transfer':
                            displayMethod = 'Bank Transfer';
                            break;
                        }
                        return pw.TableRow(
                          children: [
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(
                                displayMethod,
                                style: const pw.TextStyle(fontSize: 9),
                              ),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(
                                '${stats['count']}',
                                style: const pw.TextStyle(fontSize: 9),
                                textAlign: pw.TextAlign.center,
                              ),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(
                                '${stats['tickets']}',
                                style: const pw.TextStyle(fontSize: 9),
                                textAlign: pw.TextAlign.center,
                              ),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(
                                currencyFormatter.format(stats['amount']),
                                style: const pw.TextStyle(fontSize: 9),
                                textAlign: pw.TextAlign.right,
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                  pw.SizedBox(height: 15),
                ],

                // Detailed Transactions
                pw.Text(
                  'DETAIL TRANSAKSI',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 5),
                // Build dynamic table based on include options
                ..._buildDynamicTransactionTable(data, currencyFormatter),
              ],
            );
          },
        ),
      );

      // Save and share PDF
      final output = await getTemporaryDirectory();
      final file = File(
        '${output.path}/laporan_shift_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
      );
      await file.writeAsBytes(await pdf.save());

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Per Shift');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ PDF berhasil di-export')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Gagal export PDF: $e')));
      }
    }
  }

  List<pw.Widget> _buildDynamicTransactionTable(
    List<SalesEvent> data,
    NumberFormat currencyFormatter,
  ) {
    // Build headers and widths dynamically
    List<String> headers = ['No', 'Waktu', 'Event'];
    Map<int, pw.FlexColumnWidth> columnWidths = {
      0: const pw.FlexColumnWidth(1), // No
      1: const pw.FlexColumnWidth(2), // Waktu
      2: const pw.FlexColumnWidth(2), // Event
    };
    int colIndex = 3;

    if (_includeKasir) {
      headers.add('Kasir');
      columnWidths[colIndex++] = const pw.FlexColumnWidth(2);
    }

    if (_includeLokasi) {
      headers.add('Lokasi');
      columnWidths[colIndex++] = const pw.FlexColumnWidth(2);
    }

    headers.add('Tiket');
    columnWidths[colIndex++] = const pw.FlexColumnWidth(1);

    headers.add('Pembayaran');
    columnWidths[colIndex++] = const pw.FlexColumnWidth(2);

    headers.add('Total');
    columnWidths[colIndex++] = const pw.FlexColumnWidth(2);

    // Build header row
    List<pw.Widget> headerCells = [];
    for (int i = 0; i < headers.length; i++) {
      String header = headers[i];
      pw.TextAlign align = pw.TextAlign.left;
      if (header == 'No' || header == 'Tiket') {
        align = pw.TextAlign.center;
      } else if (header == 'Total') {
        align = pw.TextAlign.right;
      }
      headerCells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            header,
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            textAlign: align,
          ),
        ),
      );
    }

    // Build data rows
    List<pw.TableRow> dataRows = data.asMap().entries.map((entry) {
      final index = entry.key + 1;
      final transaction = entry.value;
      List<pw.Widget> cells = [];

      // No
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            '$index',
            style: const pw.TextStyle(fontSize: 7),
            textAlign: pw.TextAlign.center,
          ),
        ),
      );

      // Waktu
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            DateFormat(
              'dd/MM/yy HH:mm',
              'id_ID',
            ).format(transaction.bookingDate.toUtc().add(Duration(hours: 7))),
            style: const pw.TextStyle(fontSize: 7),
          ),
        ),
      );

      // Event
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            transaction.eventName,
            style: const pw.TextStyle(fontSize: 7),
          ),
        ),
      );

      // Kasir (conditional)
      if (_includeKasir) {
        cells.add(
          pw.Padding(
            padding: const pw.EdgeInsets.all(3),
            child: pw.Text(
              transaction.cashierName,
              style: const pw.TextStyle(fontSize: 7),
            ),
          ),
        );
      }

      // Lokasi (conditional)
      if (_includeLokasi) {
        cells.add(
          pw.Padding(
            padding: const pw.EdgeInsets.all(3),
            child: pw.Text(
              transaction.event.location.name,
              style: const pw.TextStyle(fontSize: 7),
            ),
          ),
        );
      }

      // Tiket
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            '${transaction.totalTickets}',
            style: const pw.TextStyle(fontSize: 7),
            textAlign: pw.TextAlign.center,
          ),
        ),
      );

      // Pembayaran
      String paymentText = transaction.paymentMethod;
      if (paymentText == 'N/A') {
        paymentText = '';
      }
      // Format payment method display
      String displayMethod = '';
      if (paymentText.isNotEmpty) {
        switch (paymentText.toLowerCase()) {
          case 'credit_card':
            displayMethod = 'Credit Card';
            break;
          case 'gopay':
            displayMethod = 'GoPay';
            break;
          case 'qris':
            displayMethod = 'QRIS';
            break;
          case 'midtrans':
            displayMethod = 'Midtrans';
            break;
          case 'bank_transfer':
            displayMethod = 'Bank Transfer';
            break;
          default:
            displayMethod = paymentText;
        }
      }

      // Combine method and status
      String paymentDisplay = displayMethod.isNotEmpty
          ? '$displayMethod (${transaction.paymentStatus})'
          : transaction.paymentStatus;
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            paymentDisplay,
            style: const pw.TextStyle(fontSize: 7),
          ),
        ),
      );

      // Total
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            currencyFormatter.format(transaction.totalAmount),
            style: const pw.TextStyle(fontSize: 7),
            textAlign: pw.TextAlign.right,
          ),
        ),
      );

      return pw.TableRow(children: cells);
    }).toList();

    return [
      pw.Table(
        border: pw.TableBorder.all(),
        columnWidths: columnWidths,
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: headerCells,
          ),
          ...dataRows,
        ],
      ),
    ];
  }

  Future<void> _generateExcelReport(
    List<SalesEvent> data,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
  ) async {
    try {
      // Create CSV content
      final csvData = StringBuffer();

      // Add headers
      csvData.writeln(
        'No,Tanggal Transaksi,Kasir,Total Pembayaran,Status Pembayaran,Metode Pembayaran',
      );

      // Add data
      for (var i = 0; i < data.length; i++) {
        final transaction = data[i];

        // Format payment method display (same as PDF)
        String paymentMethodText = transaction.paymentMethod;
        if (paymentMethodText == 'N/A') {
          paymentMethodText = '';
        }
        String displayMethod = '';
        if (paymentMethodText.isNotEmpty) {
          switch (paymentMethodText.toLowerCase()) {
            case 'credit_card':
              displayMethod = 'Credit Card';
              break;
            case 'gopay':
              displayMethod = 'GoPay';
              break;
            case 'qris':
              displayMethod = 'QRIS';
              break;
            case 'midtrans':
              displayMethod = 'Midtrans';
              break;
            case 'bank_transfer':
              displayMethod = 'Bank Transfer';
              break;
            default:
              displayMethod = paymentMethodText;
          }
        }

        // Combine method and status
        String paymentDisplay = displayMethod.isNotEmpty
            ? '$displayMethod (${transaction.paymentStatus})'
            : transaction.paymentStatus;

        final row = [
          (i + 1).toString(),
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(transaction.bookingDate.toUtc().add(Duration(hours: 7))),
          transaction.cashierName,
          transaction.totalAmount.toString(),
          transaction.paymentStatus,
          paymentDisplay,
        ];
        csvData.writeln(
          row.map((cell) => '"${cell.replaceAll('"', '""')}"').join(','),
        );
      }

      // Save and share as CSV (Excel can open CSV files)
      final output = await getTemporaryDirectory();
      final file = File(
        '${output.path}/laporan_shift_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv',
      );
      await file.writeAsString(csvData.toString());

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Per Shift');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Excel (CSV) berhasil di-export')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Gagal export Excel: $e')));
      }
    }
  }

  // Layout 2 kolom untuk filter opsional di desktop
  Widget _buildDesktopOptionalFilters() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildKasirFilter()),
        const SizedBox(width: 24),
        Expanded(child: _buildLokasiFilter()),
      ],
    );
  }

  // Layout 1 kolom untuk filter opsional di mobile
  Widget _buildMobileOptionalFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildKasirFilter(),
        const SizedBox(height: 24),
        _buildLokasiFilter(),
      ],
    );
  }

  // Widget filter Kasir (sama seperti sebelumnya)
  Widget _buildKasirFilter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          title: const Text('Include Kasir'),
          value: _includeKasir,
          onChanged: (value) {
            setState(() {
              _includeKasir = value ?? false;
              if (!_includeKasir) _selectedKasir = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        DropdownButtonFormField<String>(
          initialValue: _selectedKasir,
          hint: const Text('Pilih Kasir (Opsional)'),
          onChanged: _includeKasir
              ? (value) => setState(() => _selectedKasir = value)
              : null,
          items: _users.isNotEmpty
              ? _users
                    .map(
                      (user) => DropdownMenuItem<String>(
                        value: user.name as String,
                        child: Text(user.name as String),
                      ),
                    )
                    .toList()
              : [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Loading...'),
                  ),
                ],
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    );
  }

  // Widget filter Lokasi (sama seperti sebelumnya)
  Widget _buildLokasiFilter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          title: const Text('Include Lokasi'),
          value: _includeLokasi,
          onChanged: (value) {
            setState(() {
              _includeLokasi = value ?? false;
              if (!_includeLokasi) _selectedLokasi = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        DropdownButtonFormField<String>(
          initialValue: _selectedLokasi,
          hint: const Text('Pilih Lokasi (Opsional)'),
          onChanged: _includeLokasi
              ? (value) => setState(() => _selectedLokasi = value)
              : null,
          items: _locations.isNotEmpty
              ? _locations
                    .map(
                      (location) => DropdownMenuItem<String>(
                        value: location.name as String,
                        child: Text(location.name as String),
                      ),
                    )
                    .toList()
              : [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Loading...'),
                  ),
                ],
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    );
  }

  // Widget untuk filter Format dan Waktu Shift
  Widget _buildFormatAndShiftTimeFilters(bool isDesktop) {
    // Di desktop, waktu mulai dan selesai akan berdampingan
    final shiftTimeFilters = isDesktop
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildDateTimePicker(
                  label: 'Waktu Mulai Shift',
                  isStart: true,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: _buildDateTimePicker(
                  label: 'Waktu Selesai Shift',
                  isStart: false,
                ),
              ),
            ],
          )
        : Column(
            // Di mobile, akan tersusun ke bawah
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDateTimePicker(label: 'Waktu Mulai Shift', isStart: true),
              const SizedBox(height: 24),
              _buildDateTimePicker(
                label: 'Waktu Selesai Shift',
                isStart: false,
              ),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Format Laporan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _selectedFormat,
          onChanged: (value) =>
              setState(() => _selectedFormat = value ?? 'PDF'),
          items: ['PDF', 'Excel (XLS)']
              .map(
                (format) =>
                    DropdownMenuItem(value: format, child: Text(format)),
              )
              .toList(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 24),
        shiftTimeFilters,
      ],
    );
  }

  // Widget helper untuk input tanggal & waktu
  Widget _buildDateTimePicker({required String label, required bool isStart}) {
    Future<void> pickDateTime() async {
      final date = await showDatePicker(
        context: context,
        initialDate: (isStart ? _startDate : _endDate) ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );
      if (date == null) return;

      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(
          (isStart ? _startDate : _endDate) ?? DateTime.now(),
        ),
      );
      if (time == null) return;

      final newDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      setState(() {
        if (isStart) {
          _startDate = newDateTime;
        } else {
          _endDate = newDateTime;
        }
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        InkWell(
          onTap: pickDateTime,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[400]!),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today, color: Colors.grey, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    formatDateTime(isStart ? _startDate : _endDate),
                    style: GoogleFonts.poppins(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
