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
import 'package:spreadsheet_decoder/spreadsheet_decoder.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/sales_event.dart';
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
  bool _includeKasir = false;
  bool _includeLokasi = false;
  String? _selectedKasir;
  String? _selectedLokasi;
  String _selectedFormat = 'PDF';
  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;
  bool _showReport = false;
  List<SalesEvent> _reportData = [];
  bool _isLoading = false;
  List<dynamic> _users = [];
  List<dynamic> _locations = [];
  bool _isLoadingData = false;

  @override
  void initState() {
    super.initState();
    _loadUsersAndLocations();
  }

  Future<void> _loadUsersAndLocations() async {
    setState(() {
      _isLoadingData = true;
    });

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
      setState(() {
        _isLoadingData = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (state is SalesHistoryLoaded) {
          setState(() {
            _isLoading = false;
            _reportData = _applyAdditionalFilters(state.salesEvents);
            _showReport = true;
          });
        } else if (state is SalesHistoryError) {
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        } else if (state is SalesHistoryLoading) {
          setState(() {
            _isLoading = true;
          });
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

                // Tombol Tampilkan Laporan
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
                        : const Icon(Icons.visibility),
                    label: Text(_isLoading ? 'Memuat...' : 'Tampilkan Laporan'),
                    onPressed: _isLoading ? null : _loadReport,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      textStyle: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                // Tampilkan laporan jika sudah dimuat
                if (_showReport) ...[
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 24),
                  _buildReportDisplay(),
                  const SizedBox(height: 32),
                  // Tombol Download
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.download_for_offline_outlined),
                      label: const Text('Download Laporan'),
                      onPressed: () {
                        _showExportDialog(context);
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

  // Method untuk memuat laporan
  void _loadReport() {
    // Reset show report
    setState(() {
      _showReport = false;
      _reportData = [];
    });

    // Get current user info
    // Assuming we have access to auth bloc, but for now use null
    String? currentUserName;
    String? currentUserPhone;

    // Determine date filters
    DateTime? startDate;
    DateTime? endDate;

    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      startDate = _selectedDate;
      endDate = _selectedDate;
    } else if (_reportDateType == ReportDateType.range &&
        _selectedDateRange != null) {
      startDate = _selectedDateRange!.start;
      endDate = _selectedDateRange!.end;
    }

    // Load data using bloc
    context.read<SalesHistoryBloc>().add(
      LoadSalesHistory(
        currentUserName: currentUserName,
        currentUserPhone: currentUserPhone,
        startDate: startDate,
        endDate: endDate,
      ),
    );
  }

  // Method untuk menerapkan filter tambahan (kasir dan lokasi)
  List<SalesEvent> _applyAdditionalFilters(List<SalesEvent> salesEvents) {
    List<SalesEvent> filtered = salesEvents;

    // Filter by kasir
    if (_includeKasir && _selectedKasir != null) {
      filtered = filtered
          .where((event) => event.cashierName == _selectedKasir)
          .toList();
    }

    // Filter by lokasi
    if (_includeLokasi && _selectedLokasi != null) {
      filtered = filtered
          .where((event) => event.event.location.name == _selectedLokasi)
          .toList();
    }

    return filtered;
  }

  // Widget untuk menampilkan laporan
  Widget _buildReportDisplay() {
    if (_reportData.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 48,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 16),
              Text(
                'Tidak ada data penjualan untuk periode yang dipilih',
                style: GoogleFonts.poppins(
                  color: Colors.grey.shade600,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hasil Laporan',
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Text(
          'Total Transaksi: ${_reportData.length}',
          style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[700]),
        ),
        const SizedBox(height: 24),
        // Table display
        _buildReportTable(),
      ],
    );
  }

  // Widget untuk tabel laporan
  Widget _buildReportTable() {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMM yyyy, HH:mm', 'id_ID');

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('No')),
          DataColumn(label: Text('Tanggal')),
          DataColumn(label: Text('Kasir')),
          DataColumn(label: Text('Lokasi')),
          DataColumn(label: Text('Event')),
          DataColumn(label: Text('Total')),
          DataColumn(label: Text('Status')),
        ],
        rows: _reportData.asMap().entries.map((entry) {
          final index = entry.key + 1;
          final transaction = entry.value;
          return DataRow(
            cells: [
              DataCell(Text(index.toString())),
              DataCell(Text(dateFormatter.format(transaction.bookingDate))),
              DataCell(Text(transaction.cashierName)),
              DataCell(Text(transaction.event.location.name)),
              DataCell(Text(transaction.eventName)),
              DataCell(Text(currencyFormatter.format(transaction.totalAmount))),
              DataCell(_buildStatusBadge(transaction.paymentStatus)),
            ],
          );
        }).toList(),
      ),
    );
  }

  // Widget untuk status badge
  Widget _buildStatusBadge(String status) {
    Color backgroundColor;
    Color textColor;
    switch (status.toLowerCase()) {
      case 'lunas':
        backgroundColor = Colors.green.shade100;
        textColor = Colors.green.shade800;
        break;
      case 'pending':
        backgroundColor = Colors.orange.shade100;
        textColor = Colors.orange.shade800;
        break;
      case 'batal':
        backgroundColor = Colors.red.shade100;
        textColor = Colors.red.shade800;
        break;
      default:
        backgroundColor = Colors.grey.shade200;
        textColor = Colors.grey.shade800;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
    );
  }

  void _showExportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Export Data Penjualan"),
        content: const Text("Pilih format file yang ingin di-export:"),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                label: const Text("PDF"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _exportToPDF();
                },
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.table_chart, color: Colors.white),
                label: const Text("Excel"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _exportToExcel();
                },
              ),
            ],
          ),
          SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Batal"),
          ),
        ],
      ),
    );
  }

  Future<void> _exportToPDF() async {
    try {
      final pdf = pw.Document();

      // Add title page
      pdf.addPage(
        pw.Page(
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Laporan Penjualan Tiket',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 20),
                pw.Text(
                  'Tanggal Export: ${DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(DateTime.now())}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                pw.Text(
                  'Total Transaksi: ${_reportData.length}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                if (_selectedDateRange != null) ...[
                  pw.Text(
                    'Periode: ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.end)}',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                ],
                pw.SizedBox(height: 20),
              ],
            );
          },
        ),
      );

      // Add data table
      final headers = ['No', 'Tanggal', 'Kasir', 'Total', 'Status'];
      final data = _reportData.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final transaction = entry.value;
        return [
          index.toString(),
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(transaction.bookingDate),
          transaction.cashierName,
          NumberFormat.currency(
            locale: 'id_ID',
            symbol: 'Rp ',
            decimalDigits: 0,
          ).format(transaction.totalAmount),
          transaction.paymentStatus,
        ];
      }).toList();

      pdf.addPage(
        pw.Page(
          build: (pw.Context context) {
            return pw.Table.fromTextArray(
              headers: headers,
              data: data,
              border: pw.TableBorder.all(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey300,
              ),
              cellHeight: 25,
              cellAlignments: {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.center,
              },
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

  Future<void> _exportToExcel() async {
    try {
      // Create CSV content
      final csvData = StringBuffer();

      // Add headers
      csvData.writeln(
        'No,Tanggal Transaksi,Kasir,Total Pembayaran,Status Pembayaran',
      );

      // Add data
      for (var i = 0; i < _reportData.length; i++) {
        final transaction = _reportData[i];
        final row = [
          (i + 1).toString(),
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(transaction.bookingDate),
          transaction.cashierName,
          transaction.totalAmount.toString(),
          transaction.paymentStatus,
        ];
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
