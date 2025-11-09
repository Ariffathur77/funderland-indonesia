//! KEDUA
// ignore_for_file: file_names

import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:universal_html/html.dart' as html;
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/transaction.dart';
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
      // Load users (only cashiers)
      final userRepository = context.read<UserRepository>();
      final allUsers = await userRepository.getUsers();
      // Filter to only show cashiers
      _users = allUsers.where((user) {
        final role = user.role.toString().toLowerCase();
        return role.contains('kasir') || role.contains('cashier');
      }).toList();

      // Load locations
      // ignore: use_build_context_synchronously
      final locationRepository = context.read<EventLocationRepository>();
      final locations = await locationRepository.getEventLocations();
      _locations = locations;
    } catch (e) {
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
          setState(() {});
        } else if (state is SalesHistoryError) {}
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
                            : Shimmer.fromColors(
                                baseColor: Colors.grey[300]!,
                                highlightColor: Colors.grey[100]!,
                                child: const Icon(
                                  Icons.download_for_offline_outlined,
                                ),
                              ),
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
      // Load data directly from repository
      final transactions = await bookingRepository.getTransactions(
        startDate: startUtc,
        endDate: endUtc,
      );
      List<Transaction> filteredData = transactions;

      // --- AWAL PERBAIKAN: Filter Kasir & Lokasi ---
      if (_includeKasir && _selectedKasir != null) {
        filteredData = filteredData.where((event) {
          final eventCashier = event.cashierName ?? '';
          return eventCashier.toLowerCase().contains(
            _selectedKasir!.toLowerCase(),
          );
        }).toList();
      }

      // **PERBAIKAN**: Tambahkan filter untuk lokasi
      if (_includeLokasi && _selectedLokasi != null) {
        filteredData = filteredData.where((event) {
          // Asumsi lokasi ada di eventName atau model lain.
          // Di sini kita filter berdasarkan eventName sebagai fallback jika lokasi tidak ada
          // ATAU, jika Anda punya ID lokasi di transaksi, gunakan itu.
          // Untuk saat ini, kita filter berdasarkan eventName yang berisi nama lokasi
          // (Ini perlu disesuaikan jika data lokasi ada di field berbeda)
          final eventName = event.eventName.toLowerCase();
          return eventName.contains(_selectedLokasi!.toLowerCase());
        }).toList();
      }
      // --- AKHIR PERBAIKAN ---

      if (filteredData.isEmpty) {
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data yang sesuai dengan filter'),
          ),
        );
        return;
      }

      // --- AWAL PERBAIKAN: Perhitungan Total ---
      final totalTransactions = filteredData.length;
      final totalRevenue = filteredData.fold<double>(
        0,
        (sum, event) => sum + event.totalAmount,
      );

      // Hitung total tiket, tiket utama, dan tiket pendamping
      int totalTickets = 0;
      int totalRegularTickets = 0;
      int totalCompanionTickets = 0;

      for (final event in filteredData) {
        for (final detail in event.details) {
          totalRegularTickets += detail.qty;
          totalCompanionTickets += detail.companionQty;
        }
      }
      totalTickets = totalRegularTickets + totalCompanionTickets;
      // --- AKHIR PERBAIKAN ---

      // Generate report based on format
      if (_selectedFormat == 'PDF') {
        _generatePDFReport(
          filteredData,
          totalTransactions,
          totalRevenue,
          totalTickets,
          totalRegularTickets, // Kirim data tiket yang sudah benar
          totalCompanionTickets, // Kirim data tiket yang sudah benar
        );
      } else if (_selectedFormat == 'CSV') {
        _generateExcelReport(
          filteredData,
          totalTransactions,
          totalRevenue,
          totalTickets,
          totalRegularTickets,
          totalCompanionTickets,
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        // ignore: use_build_context_synchronously
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _generatePDFReport(
    List<Transaction> data,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
    int totalRegularTickets, // Terima data yang benar
    int totalCompanionTickets, // Terima data yang benar
  ) async {
    try {
      final pdf = pw.Document();

      // Payment method breakdown
      final paymentBreakdown = <String, Map<String, dynamic>>{};
      for (final event in data) {
        final method = event.paymentMethod;
        if (method == null || method.isEmpty || method == 'N/A') continue;
        if (!paymentBreakdown.containsKey(method)) {
          paymentBreakdown[method] = {'count': 0, 'amount': 0.0, 'tickets': 0};
        }

        // Hitung tiket untuk transaksi ini
        int ticketsForThisTransaction = 0;
        for (final detail in event.details) {
          ticketsForThisTransaction += detail.qty + detail.companionQty;
        }

        paymentBreakdown[method]!['count'] += 1;
        paymentBreakdown[method]!['amount'] += event.totalAmount;
        paymentBreakdown[method]!['tickets'] +=
            ticketsForThisTransaction; // Gunakan data tiket yang benar
      }

      // Get unique info for header
      data.map((e) => e.cashierName ?? 'N/A').toSet();
      final uniqueEvents = data.map((e) => e.eventName).toSet();

      // **PERBAIKAN**: Asumsi lokasi ada di eventName (sesuai filter)
      data.map((e) => e.eventName).toSet();

      final cashierInfo = _includeKasir
          ? (_selectedKasir ?? 'Semua Kasir')
          : 'N/A (Tidak Difilter)';

      final locationInfo = _includeLokasi
          ? (_selectedLokasi ?? 'Semua Lokasi')
          : 'N/A (Tidak Difilter)';

      final eventInfo = uniqueEvents.length == 1
          ? uniqueEvents.first
          : (uniqueEvents.length > 1 ? 'Multiple Events' : 'N/A');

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
                          // **PERBAIKAN**: Tampilkan data tiket yang benar
                          pw.Text(
                            '$totalTickets ($totalRegularTickets utama + $totalCompanionTickets pendamping)',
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
                                '${stats['tickets']}', // **PERBAIKAN**: Data tiket yg benar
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

      if (kIsWeb) {
        // Untuk Web: download langsung
        final pdfBytes = await pdf.save();
        final blob = html.Blob([pdfBytes]);
        final url = html.Url.createObjectUrlFromBlob(blob);

        html.Url.revokeObjectUrl(url);
      } else {
        // Untuk Android/iOS/Desktop: simpan ke file dan bagikan
        final output = await getTemporaryDirectory();
        final file = File(
          '${output.path}/laporan_shift_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
        );
        await file.writeAsBytes(await pdf.save());

        await Share.shareXFiles([
          XFile(file.path),
        ], text: 'Laporan Penjualan Per Shift');
      }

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
    List<Transaction> data,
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
            DateFormat('dd/MM/yy HH:mm', 'id_ID').format(
              transaction.bookingDate.toLocal(),
            ), // Tampilkan Waktu Lokal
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
              transaction.cashierName ?? 'N/A',
              style: const pw.TextStyle(fontSize: 7),
            ),
          ),
        );
      }

      // Lokasi (conditional) - get from transaction location if available
      if (_includeLokasi) {
        String locationText = 'N/A';
        // **PERBAIKAN**: Asumsi lokasi ada di eventName (sesuai filter)
        // Anda harus mengganti ini jika lokasi ada di field lain
        locationText = transaction.eventName;

        cells.add(
          pw.Padding(
            padding: const pw.EdgeInsets.all(3),
            child: pw.Text(
              locationText,
              style: const pw.TextStyle(fontSize: 7),
            ),
          ),
        );
      }

      // --- AWAL PERBAIKAN: Hitung total tiket per transaksi ---
      int totalTicketsForTx = 0;
      for (final detail in transaction.details) {
        totalTicketsForTx += detail.qty + detail.companionQty;
      }
      // --- AKHIR PERBAIKAN ---

      // Tiket
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            totalTicketsForTx
                .toString(), // **PERBAIKAN**: Tampilkan total tiket
            style: const pw.TextStyle(fontSize: 7),
            textAlign: pw.TextAlign.center,
          ),
        ),
      );

      // Pembayaran
      String paymentText = transaction.paymentMethod ?? '';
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

  // --- AWAL PERBAIKAN: Fungsi _generateExcelReport diperbarui ---
  Future<void> _generateExcelReport(
    List<Transaction> data,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
    int totalRegularTickets,
    int totalCompanionTickets,
  ) async {
    try {
      // Create CSV content
      final csvData = StringBuffer();

      // --- Ringkasan Laporan (Mirip PDF) ---
      csvData.writeln('LAPORAN PENJUALAN PER SHIFT');
      csvData.writeln('Funderland Indonesia');
      csvData.writeln('');

      final cashierInfo = _includeKasir
          ? (_selectedKasir ?? 'Semua Kasir')
          : 'N/A (Tidak Difilter)';
      final locationInfo = _includeLokasi
          ? (_selectedLokasi ?? 'Semua Lokasi')
          : 'N/A (Tidak Difilter)';

      csvData.writeln('INFORMASI SHIFT');
      if (_includeKasir) csvData.writeln('Kasir: "$cashierInfo"');
      if (_includeLokasi) csvData.writeln('Lokasi: "$locationInfo"');
      csvData.writeln(
        'Periode Shift: "${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(_startDate!)} - ${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(_endDate!)}"',
      );
      csvData.writeln(
        'Tanggal Export: "${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(DateTime.now())}"',
      );
      csvData.writeln('');

      csvData.writeln('RINGKASAN PENJUALAN');
      csvData.writeln('Total Transaksi: $totalTransactions');
      csvData.writeln(
        'Total Pendapatan: Rp ${totalRevenue.toStringAsFixed(0)}',
      );
      csvData.writeln('Total Tiket: $totalTickets');
      csvData.writeln('Tiket Utama: $totalRegularTickets');
      csvData.writeln('Tiket Pendamping: $totalCompanionTickets');
      csvData.writeln('');

      // --- Detail Transaksi (Kolom Dinamis) ---
      csvData.writeln('DETAIL TRANSAKSI');

      // Build headers dynamically
      List<String> headers = ['No', 'Waktu', 'Event'];
      if (_includeKasir) headers.add('Kasir');
      if (_includeLokasi) headers.add('Lokasi');
      headers.addAll([
        'Tiket Utama',
        'Tiket Pendamping',
        'Total Tiket',
        'Pembayaran',
        'Status',
        'Total',
      ]);
      csvData.writeln(headers.map((h) => '"$h"').join(','));

      // Add data rows
      for (var i = 0; i < data.length; i++) {
        final transaction = data[i];
        List<String> row = [];

        row.add((i + 1).toString());
        row.add(
          DateFormat(
            'dd/MM/yy HH:mm',
            'id_ID',
          ).format(transaction.bookingDate.toLocal()),
        ); // Tampilkan Waktu Lokal
        row.add(transaction.eventName);

        if (_includeKasir) {
          row.add(transaction.cashierName ?? 'N/A');
        }

        if (_includeLokasi) {
          // Asumsi lokasi ada di eventName (sesuai filter)
          row.add(transaction.eventName);
        }

        // Hitung tiket per transaksi
        int qty = 0;
        int companionQty = 0;
        for (final detail in transaction.details) {
          qty += detail.qty;
          companionQty += detail.companionQty;
        }
        row.add(qty.toString());
        row.add(companionQty.toString());
        row.add((qty + companionQty).toString());

        // Info Pembayaran
        String paymentMethodText = transaction.paymentMethod ?? '';
        if (paymentMethodText == 'N/A') paymentMethodText = '';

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
        row.add(displayMethod);
        row.add(transaction.paymentStatus);
        row.add(transaction.totalAmount.toStringAsFixed(0));

        csvData.writeln(
          row.map((cell) => '"${cell.replaceAll('"', '""')}"').join(','),
        );
      }

      // Tentukan nama file
      final fileName =
          'laporan_shift_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv';

      // Cek Platform
      if (kIsWeb) {
        // Untuk Web: download langsung
        final List<int> bytes = utf8.encode(csvData.toString());
        final blob = html.Blob([bytes]);
        final url = html.Url.createObjectUrlFromBlob(blob);

        html.Url.revokeObjectUrl(url);
      } else {
        // Untuk Android/iOS/Desktop: simpan ke file dan bagikan
        final output = await getTemporaryDirectory();
        final file = File('${output.path}/$fileName');
        await file.writeAsString(csvData.toString());

        await Share.shareXFiles([
          XFile(file.path),
        ], text: 'Laporan Penjualan Per Shift');
      }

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
  // --- AKHIR PERBAIKAN ---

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
          initialValue:
              _selectedKasir, // **PERBAIKAN**: Gunakan 'value' bukan 'initialValue'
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
          initialValue:
              _selectedLokasi, // **PERBAIKAN**: Gunakan 'value' bukan 'initialValue'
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
          items: ['PDF', 'CSV']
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
        // ignore: use_build_context_synchronously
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
                Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: const Icon(
                    Icons.calendar_today,
                    color: Colors.grey,
                    size: 20,
                  ),
                ),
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
