// lib/screens/content/laporan/laporan_penjualan_content.dart

import 'dart:async';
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
  bool _includeKasir = false;
  bool _includeLokasi = false;
  String? _selectedKasir;
  String? _selectedLokasi;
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
                        : const Icon(Icons.download_for_offline_outlined),
                    label: Text(_isLoading ? 'Memuat...' : 'Download Laporan'),
                    onPressed: (_isLoading || !_isDateSelected())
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
          value: _selectedKasir,
          hint: const Text('Pilih Kasir (Opsional)'),
          // Dropdown dinonaktifkan jika checkbox tidak dicentang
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
              : [],
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    );
  }

  // Widget individual untuk filter Lokasi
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
          value: _selectedLokasi,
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
          value: _selectedFormat,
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

  // Method untuk generate laporan langsung
  void _generateReport() async {
    // Show loading
    setState(() {
      _isLoading = true;
    });

    try {
      // Load data directly from repository to ensure we have latest data with payment methods
      final bookingRepository = context.read<BookingRepository>();
      final salesEvents = await bookingRepository.getSalesEvents();

      if (salesEvents.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data penjualan untuk di-generate'),
          ),
        );
        return;
      }

      // Filter data based on selected date criteria
      List<SalesEvent> filteredData = salesEvents;

      // Filter by date range
      if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
        // For daily report, include all transactions on the selected date
        final startOfDay = DateTime(
          _selectedDate!.year,
          _selectedDate!.month,
          _selectedDate!.day,
        );
        final endOfDay = startOfDay.add(const Duration(days: 1));

        filteredData = filteredData.where((event) {
          return event.bookingDate.isAfter(
                startOfDay.subtract(const Duration(seconds: 1)),
              ) &&
              event.bookingDate.isBefore(endOfDay);
        }).toList();
      } else if (_reportDateType == ReportDateType.range &&
          _selectedDateRange != null) {
        // For range report, include all transactions within the date range
        filteredData = filteredData.where((event) {
          return event.bookingDate.isAfter(
                _selectedDateRange!.start.subtract(const Duration(days: 1)),
              ) &&
              event.bookingDate.isBefore(
                _selectedDateRange!.end.add(const Duration(days: 1)),
              );
        }).toList();
      }

      if (filteredData.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data yang sesuai dengan filter tanggal'),
          ),
        );
        return;
      }

      // Apply additional filters (cashier and location)
      if (_includeKasir && _selectedKasir != null) {
        filteredData = filteredData
            .where((event) => event.cashierName == _selectedKasir)
            .toList();
      }

      if (_includeLokasi && _selectedLokasi != null) {
        filteredData = filteredData
            .where((event) => event.event.location.name == _selectedLokasi)
            .toList();
      }

      // Generate report based on format
      if (_selectedFormat == 'PDF') {
        await _exportToPDF(filteredData);
      } else {
        await _exportToExcel(filteredData);
      }
    } catch (e) {
      print('Error generating penjualan report: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _exportToPDF(List<SalesEvent> reportData) async {
    try {
      final pdf = pw.Document();

      // Prepare data with conditional columns
      final List<String> headers = ['No', 'Tanggal'];
      if (_includeKasir) headers.add('Kasir');
      if (_includeLokasi) headers.add('Lokasi');
      headers.addAll(['Event', 'Total', 'Status']);

      final data = reportData.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final transaction = entry.value;
        final List<String> row = [
          index.toString(),
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(transaction.bookingDate.toUtc().add(Duration(hours: 7))),
        ];
        if (_includeKasir) row.add(transaction.cashierName);
        if (_includeLokasi) row.add(transaction.event.location.name);
        row.addAll([
          transaction.eventName,
          NumberFormat.currency(
            locale: 'id_ID',
            symbol: 'Rp ',
            decimalDigits: 0,
          ).format(transaction.totalAmount),
          transaction.paymentStatus,
        ]);
        return row;
      }).toList();

      // Single page layout for efficiency (compact design)
      pdf.addPage(
        pw.Page(
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header
                pw.Text(
                  'Laporan Penjualan Tiket',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 12),

                // Report info - compact
                pw.Text(
                  'Export: ${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(DateTime.now())} | Total: ${reportData.length} transaksi',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                if (_selectedDateRange != null) ...[
                  pw.Text(
                    'Periode: ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.end)}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ] else if (_selectedDate != null) ...[
                  pw.Text(
                    'Tanggal: ${DateFormat('dd/MM/yyyy').format(_selectedDate!)}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
                pw.SizedBox(height: 12),

                // Data table - compact
                pw.Text(
                  'Detail Transaksi:',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Table.fromTextArray(
                  headers: headers,
                  data: data,
                  border: pw.TableBorder.all(),
                  headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 8,
                  ),
                  cellStyle: const pw.TextStyle(fontSize: 7),
                  headerDecoration: const pw.BoxDecoration(
                    color: PdfColors.grey300,
                  ),
                  cellHeight: 18,
                  cellAlignments: _buildPdfCellAlignments(),
                ),
              ],
            );
          },
        ),
      );

      // Save and share
      final output = await getTemporaryDirectory();
      final file = File(
        '${output.path}/laporan_penjualan_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
      );
      await file.writeAsBytes(await pdf.save());

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Tiket');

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

  // Helper method for PDF cell alignments based on dynamic columns
  Map<int, pw.Alignment> _buildPdfCellAlignments() {
    final alignments = <int, pw.Alignment>{};
    int index = 0;

    alignments[index++] = pw.Alignment.center; // No
    alignments[index++] = pw.Alignment.centerLeft; // Tanggal

    if (_includeKasir) {
      alignments[index++] = pw.Alignment.centerLeft; // Kasir
    }
    if (_includeLokasi) {
      alignments[index++] = pw.Alignment.centerLeft; // Lokasi
    }

    alignments[index++] = pw.Alignment.centerLeft; // Event
    alignments[index++] = pw.Alignment.centerRight; // Total
    alignments[index++] = pw.Alignment.center; // Status

    return alignments;
  }

  Future<void> _exportToExcel(List<SalesEvent> reportData) async {
    try {
      // Create CSV content
      final csvData = StringBuffer();

      // Add headers conditionally
      final List<String> headers = ['No', 'Tanggal Transaksi'];
      if (_includeKasir) headers.add('Kasir');
      if (_includeLokasi) headers.add('Lokasi');
      headers.addAll(['Event', 'Total Pembayaran', 'Status Pembayaran']);
      csvData.writeln(
        headers.map((h) => '"${h.replaceAll('"', '""')}"').join(','),
      );

      // Add data
      for (var i = 0; i < reportData.length; i++) {
        final transaction = reportData[i];
        final List<String> row = [
          (i + 1).toString(),
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(transaction.bookingDate.toUtc().add(Duration(hours: 7))),
        ];
        if (_includeKasir) row.add(transaction.cashierName);
        if (_includeLokasi) row.add(transaction.event.location.name);
        row.addAll([
          transaction.eventName,
          transaction.totalAmount.toString(),
          transaction.paymentStatus,
        ]);
        csvData.writeln(
          row.map((cell) => '"${cell.replaceAll('"', '""')}"').join(','),
        );
      }

      // Save and share as CSV (Excel can open CSV files)
      final output = await getTemporaryDirectory();
      final file = File(
        '${output.path}/laporan_penjualan_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv',
      );
      await file.writeAsString(csvData.toString());

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Tiket');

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
                const Icon(Icons.calendar_today, color: Colors.grey, size: 20),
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
