// lib/screens/content/laporan/laporan_penjualan_content.dart

import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:universal_html/html.dart' as html;
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';

// Enum untuk mempermudah pemilihan tipe tanggal
enum ReportDateType { daily, range }

class LaporanPenjualanContent extends StatefulWidget {
  const LaporanPenjualanContent({super.key});

  @override
  State<LaporanPenjualanContent> createState() =>
      _LaporanPenjualanContentState();
}

class _LaporanPenjualanContentState extends State<LaporanPenjualanContent> {
  // State variables untuk menyimpan nilai dari form
  bool _includeKasir = true; // Always include kasir by default
  bool _includeLokasi = false;
  String? _selectedKasirId;
  String? _selectedLokasiId;
  String _selectedFormat = 'PDF';
  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;
  bool _isLoading = false;
  List<dynamic> _users = [];
  List<dynamic> _locations = [];

  @override
  void initState() {
    super.initState();
    _loadUsersAndLocations();
  }

  Future<void> _loadUsersAndLocations() async {
    setState(() {});

    try {
      // Load users (only cashiers for this report)
      final userRepository = context.read<UserRepository>();
      final allUsers = await userRepository.getUsers();
      // Filter to only show cashiers (assuming role contains 'kasir' or similar)
      _users = allUsers.where((user) {
        final role = user.role.toString().toLowerCase();
        return role.contains('kasir') || role.contains('cashier');
      }).toList();

      // Load locations (not needed but keeping for compatibility)
      // ignore: use_build_context_synchronously
      final locationRepository = context.read<EventLocationRepository>();
      final locations = await locationRepository.getEventLocations();
      _locations = locations;
    } catch (e) {
      // Keep empty lists on error
      _users = [];
      _locations = [];
    } finally {
      if (mounted) {
        setState(() {});
      }
    }
  }

  // Helper untuk cek apakah tanggal sudah dipilih
  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) {
      return _selectedDate != null;
    } else if (_reportDateType == ReportDateType.range) {
      return _selectedDateRange != null;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (state is SalesHistoryError) {
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool isDesktop = constraints.maxWidth > 800;

          // Di desktop, kita bungkus dalam Card yang terpusat
          // Di mobile, kita tampilkan langsung
          Widget content = SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Laporan Penjualan Detail',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),

                // Bagian Filter Atas (Kasir & Lokasi)
                isDesktop ? _buildDesktopFilters() : _buildMobileFilters(),

                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 24),

                // Bagian Filter Bawah (Format & Tanggal)
                _buildFormatAndDateFilters(),

                const SizedBox(height: 32),

                // Tombol Download Laporan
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
                    label: Text(_isLoading ? 'Memuat...' : 'Download Laporan'),
                    onPressed: (_isLoading || !_isDateSelected())
                        ? null
                        : () async {
                            // Load sales data first
                            context.read<SalesHistoryBloc>().add(
                              LoadSalesHistory(),
                            );

                            // Wait for data to load
                            await Future.delayed(const Duration(seconds: 1));

                            // ignore: use_build_context_synchronously
                            final blocState = context
                                .read<SalesHistoryBloc>()
                                .state;

                            if (blocState is SalesHistoryLoaded) {
                              if (blocState.transactions.isNotEmpty) {
                                setState(() => _isLoading = true);

                                try {
                                  // Filter data based on selected criteria
                                  List<Transaction> filteredData =
                                      blocState.transactions;

                                  // Filter by date range
                                  if (_reportDateType == ReportDateType.daily &&
                                      _selectedDate != null) {
                                    final startOfDay = DateTime(
                                      _selectedDate!.year,
                                      _selectedDate!.month,
                                      _selectedDate!.day,
                                    );
                                    final endOfDay = startOfDay.add(
                                      const Duration(days: 1),
                                    );
                                    filteredData = filteredData.where((event) {
                                      return event.transactionDate.isAfter(
                                            startOfDay.subtract(
                                              const Duration(seconds: 1),
                                            ),
                                          ) &&
                                          event.transactionDate.isBefore(
                                            endOfDay,
                                          );
                                    }).toList();
                                  } else if (_reportDateType ==
                                          ReportDateType.range &&
                                      _selectedDateRange != null) {
                                    filteredData = filteredData.where((event) {
                                      return event.transactionDate.isAfter(
                                            _selectedDateRange!.start.subtract(
                                              const Duration(days: 1),
                                            ),
                                          ) &&
                                          event.transactionDate.isBefore(
                                            _selectedDateRange!.end.add(
                                              const Duration(days: 1),
                                            ),
                                          );
                                    }).toList();
                                  }

                                  if (filteredData.isEmpty) {
                                    // ignore: use_build_context_synchronously
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Tidak ada data yang sesuai dengan filter',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  // Always apply kasir filter since it's mandatory
                                  if (_selectedKasirId != null) {
                                    filteredData = filteredData
                                        .where(
                                          (event) =>
                                              event.cashierName ==
                                              _selectedKasirId,
                                        )
                                        .toList();
                                  }
                                  // Note: Location filtering removed as Transaction model doesn't have location info

                                  if (filteredData.isEmpty) {
                                    // ignore: use_build_context_synchronously
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Tidak ada data yang sesuai dengan filter',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  await _exportToPDF(filteredData);
                                } catch (e) {
                                  // ignore: use_build_context_synchronously
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '❌ Gagal membuat laporan: $e',
                                      ),
                                    ),
                                  );
                                } finally {
                                  if (mounted) {
                                    setState(() => _isLoading = false);
                                  }
                                }
                              } else {
                                // ignore: use_build_context_synchronously
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Tidak ada data penjualan untuk diekspor',
                                    ),
                                  ),
                                );
                              }
                            } else {
                              // ignore: use_build_context_synchronously
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Data belum siap, coba lagi dalam beberapa detik',
                                  ),
                                ),
                              );
                            }
                          },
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
      ),
    );
  }

  // Filter untuk layout Desktop (2 kolom)
  Widget _buildDesktopFilters() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildKasirFilter()),
        const SizedBox(width: 24),
        Expanded(child: _buildLokasiFilter()),
      ],
    );
  }

  // Filter untuk layout Mobile (1 kolom)
  Widget _buildMobileFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildKasirFilter(),
        const SizedBox(height: 24),
        _buildLokasiFilter(),
      ],
    );
  }

  // Widget individual untuk filter Kasir
  Widget _buildKasirFilter() {
    final isKasirReady = _users.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          title: const Text('Include Kasir'),
          value: _includeKasir,
          onChanged: (value) {
            setState(() {
              _includeKasir = value ?? false;
              if (!_includeKasir) _selectedKasirId = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        if (!_includeKasir)
          const SizedBox() // kosong jika belum dicentang
        else if (!isKasirReady)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Data kasir belum tersedia',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          DropdownButtonFormField<String>(
            initialValue: _selectedKasirId,
            hint: const Text('Pilih Kasir'),
            onChanged: (value) => setState(() => _selectedKasirId = value),
            items: _users.isNotEmpty
                ? _users
                      .map(
                        (user) => DropdownMenuItem<String>(
                          value: user.id.toString(),
                          child: Text(user.name as String),
                        ),
                      )
                      .toList()
                : [],
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
      ],
    );
  }

  // Widget individual untuk filter Lokasi
  Widget _buildLokasiFilter() {
    final isLokasiReady = _locations.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          title: const Text('Include Lokasi'),
          value: _includeLokasi,
          onChanged: (value) {
            setState(() {
              _includeLokasi = value ?? false;
              if (!_includeLokasi) _selectedLokasiId = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        if (!_includeLokasi)
          const SizedBox()
        else if (!isLokasiReady)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Data lokasi belum tersedia',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          DropdownButtonFormField<String>(
            initialValue: _selectedLokasiId,
            hint: const Text('Pilih Lokasi'),
            onChanged: (value) => setState(() => _selectedLokasiId = value),
            items: _locations.isNotEmpty
                ? _locations
                      .map(
                        (loc) => DropdownMenuItem<String>(
                          value: loc.id.toString(),
                          child: Text(loc.name as String),
                        ),
                      )
                      .toList()
                : [],
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
      ],
    );
  }

  // Widget untuk filter Format Laporan dan Tanggal
  Widget _buildFormatAndDateFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Format Laporan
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

        // Pemilihan Tipe Tanggal (Harian atau Periode)
        Text(
          'Tipe Laporan Tanggal',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SegmentedButton<ReportDateType>(
          segments: const [
            ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
            ButtonSegment(value: ReportDateType.range, label: Text('Periode')),
          ],
          selected: {_reportDateType},
          onSelectionChanged: (newSelection) {
            setState(() {
              _reportDateType = newSelection.first;
              // Clear dates when switching types to ensure proper validation
              _selectedDate = null;
              _selectedDateRange = null;
            });
          },
        ),
        const SizedBox(height: 16),

        // Tampilkan Date Picker yang sesuai
        if (_reportDateType == ReportDateType.daily)
          _buildDatePicker('Pilih Tanggal')
        else
          _buildDatePicker('Pilih Range Tanggal'),
      ],
    );
  }

  // Export to PDF with improved layout and margins

  Future<void> _exportToPDF(List<Transaction> reportData) async {
    final pdf = pw.Document();

    // Build dynamic headers based on filters - always include kasir
    final List<String> headers = ['No', 'Tanggal', 'Customer', 'Kasir'];
    headers.addAll(['Event', 'Tiket', 'Companion', 'Total', 'Status']);

    // Build data rows - always include kasir column
    final data = reportData.asMap().entries.map((entry) {
      final index = entry.key + 1;
      final e = entry.value;
      final row = <String>[
        index.toString(),
        DateFormat(
          'dd/MM/yyyy HH:mm',
          'id_ID',
        ).format(e.transactionDate.toUtc().add(const Duration(hours: 7))),
        e.customerName ?? '-',
        e.cashierName ?? '-', // Always include kasir column
      ];
      // Location column removed as Transaction model doesn't have location info
      row.addAll([
        e.eventName,
        e.details.isNotEmpty
            ? e.details.first.qty.toString()
            : '0', // ticket quantity
        e.details.isNotEmpty
            ? e.details.first.companionQty.toString()
            : '0', // companion quantity
        NumberFormat.currency(
          locale: 'id_ID',
          symbol: 'Rp ',
          decimalDigits: 0,
        ).format(e.grandTotal),
        e.paymentStatus,
      ]);
      return row;
    }).toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginTop: 40,
          marginBottom: 40,
          marginLeft: 30,
          marginRight: 30,
        ),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'LAPORAN PENJUALAN TIKET',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              _selectedDateRange != null
                  ? 'Periode: ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.end)}'
                  : 'Tanggal: ${DateFormat('dd/MM/yyyy').format(_selectedDate ?? DateTime.now())}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Total Data: ${reportData.length} transaksi',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 4),
            // Add summary totals
            pw.Text(
              'Total Tiket: ${_calculateTotalTickets(reportData)} | Total Pendamping: ${_calculateTotalCompanions(reportData)} | Total Pendapatan: ${_calculateTotalRevenue(reportData)}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.Divider(),
          ],
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ),
        build: (context) => [
          // ignore: deprecated_member_use
          pw.Table.fromTextArray(
            headers: headers,
            data: data,
            border: pw.TableBorder.all(width: 0.5),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            // headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellAlignments: _buildPdfCellAlignments(),
            columnWidths: _buildPdfColumnWidths(headers.length),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 4,
            ),
            headerPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 6,
            ),
          ),
        ],
      ),
    );

    // Save and share
    final bytes = await pdf.save();
    final dateNow = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());

    if (kIsWeb) {
      final blob = html.Blob([bytes]);
      final url = html.Url.createObjectUrlFromBlob(blob);
      html.AnchorElement(href: url)
        ..setAttribute('download', 'laporan_penjualan_$dateNow.pdf')
        ..click();
      html.Url.revokeObjectUrl(url);
    } else {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/laporan_penjualan_$dateNow.pdf');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Tiket');
    }

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('✅ PDF berhasil di-export')));
    }
  }

  // Helper method for PDF cell alignments based on dynamic columns - always include kasir
  Map<int, pw.Alignment> _buildPdfCellAlignments() {
    final alignments = <int, pw.Alignment>{};
    int index = 0;

    alignments[index++] = pw.Alignment.center; // No
    alignments[index++] = pw.Alignment.centerLeft; // Tanggal
    alignments[index++] = pw.Alignment.centerLeft; // Customer
    alignments[index++] = pw.Alignment.centerLeft; // Kasir (always included)

    alignments[index++] = pw.Alignment.centerLeft; // Event
    alignments[index++] = pw.Alignment.centerRight; // Tiket
    alignments[index++] = pw.Alignment.centerRight; // Companion
    alignments[index++] = pw.Alignment.centerRight; // Total
    alignments[index++] = pw.Alignment.center; // Status

    return alignments;
  }

  // Helper method for PDF column widths to prevent cutoff - always include kasir
  Map<int, pw.TableColumnWidth> _buildPdfColumnWidths(int columnCount) {
    final widths = <int, pw.TableColumnWidth>{};

    // Base widths for standard columns
    widths[0] = const pw.FixedColumnWidth(25); // No
    widths[1] = const pw.FixedColumnWidth(70); // Tanggal
    widths[2] = const pw.FixedColumnWidth(60); // Customer
    widths[3] = const pw.FixedColumnWidth(60); // Kasir (always included)

    int currentIndex = 4;

    // Remaining columns get flexible width
    final remainingColumns = columnCount - currentIndex;
    if (remainingColumns > 0) {
      final flexibleWidth =
          (595 -
              20 -
              20 -
              25 -
              70 -
              60 - // Customer column
              60) / // Kasir column (always included)
          remainingColumns; // A4 width minus margins minus fixed columns
      for (int i = currentIndex; i < columnCount; i++) {
        widths[i] = pw.FixedColumnWidth(flexibleWidth);
      }
    }

    return widths;
  }

  // Helper methods for calculating totals
  int _calculateTotalTickets(List<Transaction> data) {
    return data.fold(0, (sum, transaction) {
      if (transaction.details.isNotEmpty) {
        return sum + transaction.details.first.qty;
      }
      return sum;
    });
  }

  int _calculateTotalCompanions(List<Transaction> data) {
    return data.fold(0, (sum, transaction) {
      if (transaction.details.isNotEmpty) {
        return sum + transaction.details.first.companionQty;
      }
      return sum;
    });
  }

  String _calculateTotalRevenue(List<Transaction> data) {
    final total = data.fold<int>(
      0,
      (sum, transaction) => sum + transaction.grandTotal,
    );
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(total);
  }

  // Widget helper untuk menampilkan field tanggal
  Widget _buildDatePicker(String label) {
    String displayText;
    if (_reportDateType == ReportDateType.daily) {
      displayText = _selectedDate != null
          ? DateFormat('dd/MM/yyyy').format(_selectedDate!)
          : 'Pilih Tanggal';
    } else {
      displayText = _selectedDateRange != null
          ? '${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.end)}'
          : 'Pilih Range Tanggal';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            if (_reportDateType == ReportDateType.daily) {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate ?? DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (picked != null) {
                setState(() {
                  _selectedDate = picked;
                  _selectedDateRange =
                      null; // Clear range when daily is selected
                });
              }
            } else {
              final picked = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 30)),
                initialDateRange:
                    _selectedDateRange ??
                    DateTimeRange(
                      start: DateTime.now().subtract(const Duration(days: 30)),
                      end: DateTime.now(),
                    ),
              );
              if (picked != null) {
                setState(() {
                  _selectedDateRange = picked;
                  _selectedDate =
                      null; // Clear single date when range is selected
                });
              }
            }
          },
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
                    displayText,
                    style: TextStyle(
                      color:
                          displayText == 'Pilih Tanggal' ||
                              displayText == 'Pilih Range Tanggal'
                          ? Colors.grey
                          : Colors.black,
                    ),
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
