// lib/screens/content/laporan/laporan_penjualan_content.dart
// ignore_for_file: file_names, deprecated_member_use

import 'dart:typed_data';

import 'package:excel/excel.dart' as ex;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';

// ✅ app_responsive (pakai ResponsiveHelper & AppSizes)
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// timezone
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum ReportDateType { daily, range }

class LaporanPenjualanContent extends StatefulWidget {
  const LaporanPenjualanContent({super.key});

  @override
  State<LaporanPenjualanContent> createState() =>
      _LaporanPenjualanContentState();
}

class _LaporanPenjualanContentState extends State<LaporanPenjualanContent> {
  bool _includeKasir = true;
  bool _includeLokasi = false;

  String? _selectedKasirName;
  String? _selectedLokasiId;

  String _selectedFormat = 'PDF'; // PDF | EXCEL

  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;

  bool _isLoading = false;
  List<dynamic> _users = [];
  List<dynamic> _locations = [];

  final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // =========================
  // TIMEZONE
  // =========================
  static bool _tzInited = false;

  tz.Location _jakarta() {
    if (!_tzInited) {
      tzdata.initializeTimeZones();
      _tzInited = true;
    }
    return tz.getLocation('Asia/Jakarta');
  }

  tz.TZDateTime _toWib(DateTime dt) {
    final utc = dt.isUtc
        ? dt
        : DateTime.utc(
            dt.year,
            dt.month,
            dt.day,
            dt.hour,
            dt.minute,
            dt.second,
          );
    return tz.TZDateTime.from(utc, _jakarta());
  }

  String _fmtWib(DateTime dt) {
    return DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(_toWib(dt));
  }

  @override
  void initState() {
    super.initState();
    _jakarta();
    _loadUsersAndLocations();
  }

  Future<void> _loadUsersAndLocations() async {
    try {
      final userRepo = context.read<UserRepository>();
      final locRepo = context.read<EventLocationRepository>();

      final users = await userRepo.getUsers();
      _users = users
          .where(
            (u) =>
                u.role.toString().toLowerCase().contains('kasir') ||
                u.role.toString().toLowerCase().contains('cashier'),
          )
          .toList();

      _locations = await locRepo.getEventLocations();
    } catch (_) {
      _users = [];
      _locations = [];
    }
    if (mounted) setState(() {});
  }

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    return _selectedDateRange != null;
  }

  void _startGenerate() {
    if (_isLoading) return;

    if (!_isDateSelected()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih tanggal / periode terlebih dahulu'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    context.read<SalesHistoryBloc>().add(LoadSalesHistory());
  }

  // =========================================================
  // BUILD
  // =========================================================
  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);
    final isTablet = ResponsiveHelper.isTablet(context);

    // padding yang lebih aman untuk konten admin (lebih rapat daripada default AppSizes)
    final double hPad = isDesktop ? 32 : (isTablet ? 24 : 16);
    final double vPad = isMobile ? 16 : 24;

    final double titleSize = isDesktop ? 26 : (isTablet ? 24 : 22);

    return BlocConsumer<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) async {
        if (!_isLoading) return;

        if (state is SalesHistoryError) {
          if (mounted) setState(() => _isLoading = false);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('❌ ${state.message}')));
          return;
        }

        if (state is SalesHistoryLoaded) {
          try {
            var data = _filterByDate(state.transactions);
            data = _filterKasirLokasiSafe(data);

            if (data.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tidak ada data sesuai filter')),
              );
              return;
            }

            await _showPreviewDialog(data);
          } finally {
            if (mounted) setState(() => _isLoading = false);
          }
        }
      },
      builder: (context, state) {
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Laporan Penjualan',
                style: GoogleFonts.poppins(
                  fontSize: titleSize,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Generate laporan transaksi berdasarkan periode dan filter',
                style: GoogleFonts.poppins(
                  color: Colors.grey[600],
                  fontSize: sizes.body,
                ),
              ),
              const SizedBox(height: 20),

              _sectionCard(
                title: 'Filter Data',
                child: isDesktop
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildKasirFilter(isMobile: isMobile),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildLokasiFilter(isMobile: isMobile),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          _buildKasirFilter(isMobile: isMobile),
                          const SizedBox(height: 16),
                          _buildLokasiFilter(isMobile: isMobile),
                        ],
                      ),
              ),

              const SizedBox(height: 16),

              _sectionCard(
                title: 'Tanggal & Format',
                child: _buildFormatAndDateFilters(
                  isMobile: isMobile,
                  isDesktop: isDesktop,
                ),
              ),

              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: (_isLoading || !_isDateSelected())
                      ? null
                      : _startGenerate,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.visibility),
                  label: Text(
                    _isLoading ? 'Memproses...' : 'Preview & Download',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: isMobile ? 14 : 16),
                    backgroundColor: Colors.blue.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =========================================================
  // UI SECTION
  // =========================================================
  Widget _sectionCard({required String title, required Widget child}) {
    final sizes = AppSizes.of(context);
    return SizedBox(
      width: double.infinity,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(sizes.radius),
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(sizes.radius),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDec({String? label, String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  Widget _buildKasirFilter({required bool isMobile}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Include Kasir', style: GoogleFonts.poppins()),
          value: _includeKasir,
          onChanged: (v) {
            setState(() {
              _includeKasir = v ?? false;
              if (!_includeKasir) _selectedKasirName = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
        ),
        if (_includeKasir)
          DropdownButtonFormField<String>(
            value: _selectedKasirName,
            isExpanded: true,
            hint: const Text('Pilih Kasir'),
            items: _users
                .map(
                  (u) => DropdownMenuItem(
                    value: u.name.toString(),
                    child: Text(
                      u.name.toString(),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _selectedKasirName = v),
            decoration: _inputDec(hint: 'Pilih Kasir'),
          ),
      ],
    );
  }

  Widget _buildLokasiFilter({required bool isMobile}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Include Lokasi', style: GoogleFonts.poppins()),
          value: _includeLokasi,
          onChanged: (v) {
            setState(() {
              _includeLokasi = v ?? false;
              if (!_includeLokasi) _selectedLokasiId = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
        ),
        if (_includeLokasi)
          DropdownButtonFormField<String>(
            value: _selectedLokasiId,
            isExpanded: true,
            hint: const Text('Pilih Lokasi'),
            items: _locations
                .map(
                  (l) => DropdownMenuItem(
                    value: l.id.toString(),
                    child: Text(
                      l.name.toString(),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _selectedLokasiId = v),
            decoration: _inputDec(hint: 'Pilih Lokasi'),
          ),
      ],
    );
  }

  Widget _buildFormatAndDateFilters({
    required bool isMobile,
    required bool isDesktop,
  }) {
    Widget dateTypeSegment() {
      final seg = SegmentedButton<ReportDateType>(
        segments: const [
          ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
          ButtonSegment(value: ReportDateType.range, label: Text('Periode')),
        ],
        selected: {_reportDateType},
        onSelectionChanged: (s) {
          setState(() {
            _reportDateType = s.first;
            _selectedDate = null;
            _selectedDateRange = null;
          });
        },
      );

      // mobile: kasih horizontal scroll supaya aman
      if (isMobile) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 320),
            child: seg,
          ),
        );
      }

      return seg;
    }

    final formatField = DropdownButtonFormField<String>(
      value: _selectedFormat,
      isExpanded: true,
      items: const [
        DropdownMenuItem(value: 'PDF', child: Text('PDF')),
        DropdownMenuItem(value: 'EXCEL', child: Text('Excel (.xlsx)')),
      ],
      onChanged: (v) => setState(() => _selectedFormat = v ?? 'PDF'),
      decoration: _inputDec(label: 'Format Laporan'),
    );

    final dateField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dateTypeSegment(),
        const SizedBox(height: 14),
        _buildDatePicker(isMobile: isMobile),
      ],
    );

    // tablet/desktop: 2 kolom biar lega
    if (!isMobile) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: formatField),
          const SizedBox(width: 16),
          Expanded(child: dateField),
        ],
      );
    }

    // mobile: 1 kolom
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [formatField, const SizedBox(height: 14), dateField],
    );
  }

  Widget _buildDatePicker({required bool isMobile}) {
    final text = _reportDateType == ReportDateType.daily
        ? (_selectedDate == null
              ? 'Pilih Tanggal'
              : DateFormat('dd/MM/yyyy').format(_selectedDate!))
        : (_selectedDateRange == null
              ? 'Pilih Range Tanggal'
              : '${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.start)}'
                    ' - ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.end)}');

    return InkWell(
      onTap: () async {
        if (_reportDateType == ReportDateType.daily) {
          final d = await showDatePicker(
            context: context,
            initialDate: _selectedDate ?? DateTime.now(),
            firstDate: DateTime(2020),
            lastDate: DateTime.now(),
          );
          if (d != null) setState(() => _selectedDate = d);
        } else {
          final r = await showDateRangePicker(
            context: context,
            firstDate: DateTime(2020),
            lastDate: DateTime.now(),
          );
          if (r != null) setState(() => _selectedDateRange = r);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: GoogleFonts.poppins(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // FILTER DATE
  // =========================================================
  List<Transaction> _filterByDate(List<Transaction> items) {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      final start = tz.TZDateTime(
        _jakarta(),
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
      );
      final end = start.add(const Duration(days: 1));

      return items
          .where(
            (t) =>
                !_toWib(t.transactionDate).isBefore(start) &&
                _toWib(t.transactionDate).isBefore(end),
          )
          .toList();
    }

    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      final start = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
      );
      final end = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.end.year,
        _selectedDateRange!.end.month,
        _selectedDateRange!.end.day,
      ).add(const Duration(days: 1));

      return items
          .where(
            (t) =>
                !_toWib(t.transactionDate).isBefore(start) &&
                _toWib(t.transactionDate).isBefore(end),
          )
          .toList();
    }

    return items;
  }

  // =========================================================
  // FILTER KASIR/LOKASI (SAFE)
  // =========================================================
  List<Transaction> _filterKasirLokasiSafe(List<Transaction> items) {
    if (!_includeKasir && !_includeLokasi) return items;

    bool hasToJson(Transaction t) {
      try {
        // ignore: unnecessary_statements
        (t as dynamic).toJson;
        return true;
      } catch (_) {
        return false;
      }
    }

    if (items.isEmpty) return items;
    if (!hasToJson(items.first)) return items;

    var out = items;

    if (_includeKasir && (_selectedKasirName ?? '').trim().isNotEmpty) {
      final target = _selectedKasirName!.trim().toLowerCase();
      out = out.where((t) {
        final m = (t as dynamic).toJson() as Map<String, dynamic>;
        final kasir =
            (m['cashierName'] ??
                    m['kasirName'] ??
                    m['createdByName'] ??
                    m['userName'] ??
                    '')
                .toString()
                .toLowerCase();
        return kasir.contains(target);
      }).toList();
    }

    if (_includeLokasi && (_selectedLokasiId ?? '').trim().isNotEmpty) {
      final target = _selectedLokasiId!.trim();
      out = out.where((t) {
        final m = (t as dynamic).toJson() as Map<String, dynamic>;
        final lokasi =
            (m['locationId'] ?? m['eventLocationId'] ?? m['lokasiId'] ?? '')
                .toString();
        return lokasi == target;
      }).toList();
    }

    return out;
  }

  // =========================================================
  // PREVIEW DIALOG
  // =========================================================
  Future<void> _showPreviewDialog(List<Transaction> data) async {
    final total = data.fold<num>(0, (p, e) => p + (e.grandTotal ?? 0));
    final previewRows = data.take(20).toList();

    final confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final isMobile =
            ResponsiveHelper.isMobile(ctx) ||
            ResponsiveHelper.isMobileSmall(ctx);

        return Dialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 18,
            vertical: 18,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.visibility),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Preview Laporan (${_selectedFormat.toUpperCase()})',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Total data: ${data.length} transaksi',
                    style: GoogleFonts.poppins(fontSize: 13.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Grand total: ${_currency.format(total)}',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('No')),
                          DataColumn(label: Text('Tanggal')),
                          DataColumn(label: Text('Customer')),
                          DataColumn(label: Text('Total')),
                          DataColumn(label: Text('Status')),
                        ],
                        rows: previewRows.asMap().entries.map((e) {
                          final i = e.key + 1;
                          final t = e.value;
                          return DataRow(
                            cells: [
                              DataCell(Text(i.toString())),
                              DataCell(Text(_fmtWib(t.transactionDate))),
                              DataCell(
                                Text((t.customerName ?? '-').toString()),
                              ),
                              DataCell(
                                Text(_currency.format(t.grandTotal ?? 0)),
                              ),
                              DataCell(Text(t.paymentStatus.toString())),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    previewRows.length < data.length
                        ? 'Preview menampilkan ${previewRows.length} dari ${data.length} data.'
                        : 'Preview menampilkan semua data.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.pop(ctx, false),
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.pop(ctx, true),
                          icon: const Icon(Icons.download),
                          label: Text(
                            _selectedFormat == 'PDF'
                                ? 'Download PDF'
                                : 'Download Excel',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (confirm == true) {
      if (_selectedFormat == 'PDF') {
        await _exportToPDF(data);
      } else {
        await _exportToExcel(data);
      }
    }
  }

  // =========================================================
  // EXPORT PDF
  // =========================================================
  Future<void> _exportToPDF(List<Transaction> data) async {
    final pdf = pw.Document();
    final total = data.fold<num>(0, (p, e) => p + (e.grandTotal ?? 0));

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Text(
            'Laporan Penjualan',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text('Total transaksi: ${data.length}'),
          pw.Text('Grand total: ${_currency.format(total)}'),
          pw.SizedBox(height: 12),
          pw.Table.fromTextArray(
            headers: const ['No', 'Tanggal', 'Customer', 'Total', 'Status'],
            data: data.asMap().entries.map((e) {
              final i = e.key + 1;
              final t = e.value;
              return [
                i.toString(),
                _fmtWib(t.transactionDate),
                t.customerName ?? '-',
                _currency.format(t.grandTotal ?? 0),
                t.paymentStatus.toString(),
              ];
            }).toList(),
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    await FileSaver.instance.saveFile(
      name: 'laporan_penjualan',
      bytes: Uint8List.fromList(bytes),
      ext: 'pdf',
      mimeType: MimeType.pdf,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('✅ PDF berhasil diunduh')));
  }

  // =========================================================
  // EXPORT EXCEL (NO setColAutoFit)
  // =========================================================
  Future<void> _exportToExcel(List<Transaction> data) async {
    final excel = ex.Excel.createExcel();
    final sheet = excel['Laporan Penjualan'];

    sheet.appendRow([
      ex.TextCellValue('No'),
      ex.TextCellValue('Tanggal (WIB)'),
      ex.TextCellValue('Customer'),
      ex.TextCellValue('Total'),
      ex.TextCellValue('Status'),
    ]);

    for (final entry in data.asMap().entries) {
      final i = entry.key + 1;
      final t = entry.value;

      sheet.appendRow([
        ex.IntCellValue(i),
        ex.TextCellValue(_fmtWib(t.transactionDate)),
        ex.TextCellValue((t.customerName ?? '-').toString()),
        ex.DoubleCellValue(((t.grandTotal ?? 0)).toDouble()),
        ex.TextCellValue(t.paymentStatus.toString()),
      ]);
    }

    final bytes = excel.encode();
    if (bytes == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ Gagal membuat file Excel')),
      );
      return;
    }

    await FileSaver.instance.saveFile(
      name: 'laporan_penjualan',
      bytes: Uint8List.fromList(bytes),
      ext: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('✅ Excel berhasil diunduh')));
  }
}
