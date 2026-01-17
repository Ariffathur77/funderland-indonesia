// lib/screens/content/laporan/laporan_rekap_content.dart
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
import 'package:shimmer/shimmer.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// ✅ timezone safe init
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';

enum ReportDateType { daily, range }

class LaporanRekapContent extends StatefulWidget {
  const LaporanRekapContent({super.key});

  @override
  State<LaporanRekapContent> createState() => _LaporanRekapContentState();
}

class _LaporanRekapContentState extends State<LaporanRekapContent> {
  String _selectedFormat = 'PDF'; // PDF / EXCEL
  ReportDateType _reportDateType = ReportDateType.daily;

  DateTime? _selectedDate; // picker dianggap WIB
  DateTimeRange? _selectedDateRange; // picker dianggap WIB

  bool _isLoading = false;

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // =========================
  // ✅ TIMEZONE SAFE (NO LATE)
  // =========================
  static bool _tzInited = false;

  tz.Location _jakarta() {
    if (!_tzInited) {
      tzdata.initializeTimeZones();
      _tzInited = true;
    }
    return tz.getLocation('Asia/Jakarta');
  }

  /// FIX UTC -> WIB
  /// - dt.isUtc => aman
  /// - dt bukan UTC => anggap itu UTC (kasus API kirim tanpa "Z")
  tz.TZDateTime _toWib(DateTime dt) {
    final DateTime utc = dt.isUtc
        ? dt
        : DateTime.utc(
            dt.year,
            dt.month,
            dt.day,
            dt.hour,
            dt.minute,
            dt.second,
            dt.millisecond,
            dt.microsecond,
          );
    return tz.TZDateTime.from(utc, _jakarta());
  }

  tz.TZDateTime _wibNow() => _toWib(DateTime.now());

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    if (_reportDateType == ReportDateType.range) {
      return _selectedDateRange != null;
    }
    return false;
  }

  InputDecoration _dec({String? label, String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  @override
  void initState() {
    super.initState();
    _jakarta(); // init tz early
  }

  // =========================
  // BUILD
  // =========================
  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isTablet = ResponsiveHelper.isTablet(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    // Admin-style padding (lebih rapat dari default AppSizes.vPadding)
    final double hPad = isDesktop ? 32 : (isTablet ? 24 : 16);
    final double vPad = isMobile ? 16 : 24;

    final double titleSize = isDesktop ? 28 : (isTablet ? 26 : 22);

    final content = SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Laporan Rekap Penjualan',
            style: GoogleFonts.poppins(
              fontSize: titleSize,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Generate rekap transaksi berdasarkan tanggal/periode.',
            style: GoogleFonts.poppins(
              fontSize: sizes.caption,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 20),

          _sectionCard(
            sizes: sizes,
            title: 'Tanggal & Format',
            child: _buildFormatAndDateFilters(
              sizes: sizes,
              isMobile: isMobile,
              isDesktop: isDesktop,
            ),
          ),

          const SizedBox(height: 22),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: const Icon(Icons.download_for_offline_outlined),
                    ),
              label: Text(
                _isLoading ? 'Memuat...' : 'Download Laporan',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
              ),
              onPressed: (_isLoading || !_isDateSelected())
                  ? null
                  : _generateReport,
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: isMobile ? 14 : 16),
                backgroundColor: Colors.blue.shade700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(sizes.radius),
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
              borderRadius: BorderRadius.circular(sizes.radius),
            ),
            child: content,
          ),
        ),
      );
    }

    return content;
  }

  // =========================
  // UI HELPERS
  // =========================
  Widget _sectionCard({
    required AppSizes sizes,
    required String title,
    required Widget child,
  }) {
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

  Widget _buildFormatAndDateFilters({
    required AppSizes sizes,
    required bool isMobile,
    required bool isDesktop,
  }) {
    // ✅ segmented aman di mobile (scroll horizontal)
    Widget dateTypeSegment() {
      final seg = SegmentedButton<ReportDateType>(
        segments: const [
          ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
          ButtonSegment(value: ReportDateType.range, label: Text('Periode')),
        ],
        selected: {_reportDateType},
        onSelectionChanged: (newSelection) {
          setState(() {
            _reportDateType = newSelection.first;
            _selectedDate = null;
            _selectedDateRange = null;
          });
        },
      );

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

    // ✅ dropdown anti overflow
    final formatItems = const [
      _FormatItem('PDF', 'PDF'),
      _FormatItem('EXCEL', 'Excel (.xlsx)'),
    ];

    final formatField = DropdownButtonFormField<String>(
      isExpanded: true,
      value: _selectedFormat,
      onChanged: (value) => setState(() => _selectedFormat = value ?? 'PDF'),
      items: formatItems
          .map(
            (it) => DropdownMenuItem<String>(
              value: it.value,
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  it.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          )
          .toList(),
      selectedItemBuilder: (context) {
        return formatItems
            .map(
              (it) => Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  it.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList();
      },
      decoration: _dec(label: 'Format Laporan'),
    );

    final dateField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dateTypeSegment(),
        const SizedBox(height: 14),
        _buildDatePicker(isMobile: isMobile),
      ],
    );

    // ✅ tablet/desktop: 2 kolom biar lega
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

    // ✅ mobile: 1 kolom
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [formatField, const SizedBox(height: 14), dateField],
    );
  }

  Widget _buildDatePicker({required bool isMobile}) {
    String text = 'Pilih Tanggal';

    if (_reportDateType == ReportDateType.daily) {
      text = (_selectedDate == null)
          ? 'Pilih Tanggal'
          : DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!);
    } else {
      text = (_selectedDateRange == null)
          ? 'Pilih Range Tanggal'
          : '${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)}'
                ' - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}';
    }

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
            initialDateRange: _selectedDateRange,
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================
  // FILTER DATE (WIB)
  // =========================
  List<Transaction> _filterByDate(List<Transaction> items) {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      final startWib = tz.TZDateTime(
        _jakarta(),
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
      );
      final endWib = startWib.add(const Duration(days: 1));

      return items.where((t) {
        final dtWib = _toWib(t.transactionDate);
        return !dtWib.isBefore(startWib) && dtWib.isBefore(endWib);
      }).toList();
    }

    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      final startWib = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
      );
      final endWib = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.end.year,
        _selectedDateRange!.end.month,
        _selectedDateRange!.end.day,
      ).add(const Duration(days: 1));

      return items.where((t) {
        final dtWib = _toWib(t.transactionDate);
        return !dtWib.isBefore(startWib) && dtWib.isBefore(endWib);
      }).toList();
    }

    return items;
  }

  String _periodText() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      return 'Harian: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}';
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      return 'Periode: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)}'
          ' - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}';
    }
    return '-';
  }

  // =========================
  // GENERATE
  // =========================
  Future<void> _generateReport() async {
    if (_isLoading) return;

    if (!_isDateSelected()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih tanggal / periode terlebih dahulu'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final bookingRepository = context.read<BookingRepository>();
      final transactions = await bookingRepository.getTransactions();

      if (transactions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data penjualan untuk di-generate'),
          ),
        );
        return;
      }

      final filtered = _filterByDate(transactions);

      if (filtered.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada data sesuai filter tanggal')),
        );
        return;
      }

      final totalTransactions = filtered.length;
      final totalRevenue = filtered.fold<int>(
        0,
        (sum, t) => sum + (t.grandTotal ?? 0),
      );

      final paymentBreakdown = <String, Map<String, int>>{};
      final statusBreakdown = <String, Map<String, int>>{};
      final cashierBreakdown = <String, Map<String, int>>{};

      for (final t in filtered) {
        final method = (t.paymentMethod ?? '').trim();
        if (method.isNotEmpty) {
          paymentBreakdown.putIfAbsent(method, () => {'count': 0, 'amount': 0});
          paymentBreakdown[method]!['count'] =
              (paymentBreakdown[method]!['count'] ?? 0) + 1;
          paymentBreakdown[method]!['amount'] =
              (paymentBreakdown[method]!['amount'] ?? 0) + (t.grandTotal ?? 0);
        }

        final status = t.paymentStatus.trim().isEmpty
            ? 'UNKNOWN'
            : t.paymentStatus.trim();
        statusBreakdown.putIfAbsent(status, () => {'count': 0, 'amount': 0});
        statusBreakdown[status]!['count'] =
            (statusBreakdown[status]!['count'] ?? 0) + 1;
        statusBreakdown[status]!['amount'] =
            (statusBreakdown[status]!['amount'] ?? 0) + (t.grandTotal ?? 0);

        final cashier = (t.cashierName ?? 'UNKNOWN').trim();
        cashierBreakdown.putIfAbsent(cashier, () => {'count': 0, 'amount': 0});
        cashierBreakdown[cashier]!['count'] =
            (cashierBreakdown[cashier]!['count'] ?? 0) + 1;
        cashierBreakdown[cashier]!['amount'] =
            (cashierBreakdown[cashier]!['amount'] ?? 0) + (t.grandTotal ?? 0);
      }

      if (_selectedFormat == 'PDF') {
        await _exportPdf(
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          paymentBreakdown: paymentBreakdown,
          statusBreakdown: statusBreakdown,
          cashierBreakdown: cashierBreakdown,
        );
      } else {
        await _exportExcel(
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          paymentBreakdown: paymentBreakdown,
          statusBreakdown: statusBreakdown,
          cashierBreakdown: cashierBreakdown,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ ${_selectedFormat.toUpperCase()} berhasil diunduh'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // =========================
  // EXPORT PDF
  // =========================
  Future<void> _exportPdf({
    required int totalTransactions,
    required int totalRevenue,
    required Map<String, Map<String, int>> paymentBreakdown,
    required Map<String, Map<String, int>> statusBreakdown,
    required Map<String, Map<String, int>> cashierBreakdown,
  }) async {
    final pdf = pw.Document();

    pw.Widget cell(
      String text, {
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );
    }

    pw.Widget breakdownTable(String title, Map<String, Map<String, int>> map) {
      final entries = map.entries.toList()
        ..sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );

      return pw.Table(
        border: pw.TableBorder.all(width: 0.5),
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          1: const pw.FlexColumnWidth(1),
          2: const pw.FlexColumnWidth(2),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              cell(title, bold: true),
              cell('Jumlah', bold: true, align: pw.TextAlign.center),
              cell('Total', bold: true, align: pw.TextAlign.right),
            ],
          ),
          ...entries.map((e) {
            final count = e.value['count'] ?? 0;
            final amount = e.value['amount'] ?? 0;
            return pw.TableRow(
              children: [
                cell(e.key),
                cell('$count', align: pw.TextAlign.center),
                cell(_currency.format(amount), align: pw.TextAlign.right),
              ],
            );
          }),
        ],
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(30),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ),
        build: (ctx) => [
          pw.Center(
            child: pw.Text(
              'LAPORAN REKAP PENJUALAN',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(_periodText(), style: const pw.TextStyle(fontSize: 10)),
          pw.Text(
            'Export (WIB): ${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(_wibNow())}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'RINGKASAN',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Transaksi',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      '$totalTransactions',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Pendapatan',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      _currency.format(totalRevenue),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          if (paymentBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN METODE PEMBAYARAN',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            breakdownTable('Metode', paymentBreakdown),
            pw.SizedBox(height: 12),
          ],
          if (statusBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN STATUS PEMBAYARAN',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            breakdownTable('Status', statusBreakdown),
            pw.SizedBox(height: 12),
          ],
          if (cashierBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN KASIR',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            breakdownTable('Kasir', cashierBreakdown),
          ],
        ],
      ),
    );

    final bytes = await pdf.save();
    final baseName =
        'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  // =========================
  // EXPORT EXCEL (.xlsx)
  // =========================
  Future<void> _exportExcel({
    required int totalTransactions,
    required int totalRevenue,
    required Map<String, Map<String, int>> paymentBreakdown,
    required Map<String, Map<String, int>> statusBreakdown,
    required Map<String, Map<String, int>> cashierBreakdown,
  }) async {
    final excel = ex.Excel.createExcel();
    final sheet = excel['Rekap Penjualan'];

    sheet.appendRow([ex.TextCellValue('LAPORAN REKAP PENJUALAN')]);
    sheet.appendRow([ex.TextCellValue('Funderland Indonesia')]);
    sheet.appendRow([ex.TextCellValue('')]);

    sheet.appendRow([
      ex.TextCellValue('Periode'),
      ex.TextCellValue(_periodText()),
    ]);
    sheet.appendRow([
      ex.TextCellValue('Export (WIB)'),
      ex.TextCellValue(
        DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(_wibNow()),
      ),
    ]);
    sheet.appendRow([ex.TextCellValue('')]);

    sheet.appendRow([ex.TextCellValue('RINGKASAN')]);
    sheet.appendRow([
      ex.TextCellValue('Total Transaksi'),
      ex.IntCellValue(totalTransactions),
    ]);
    sheet.appendRow([
      ex.TextCellValue('Total Pendapatan'),
      ex.IntCellValue(totalRevenue),
    ]);
    sheet.appendRow([ex.TextCellValue('')]);

    void writeBreakdown(String title, Map<String, Map<String, int>> map) {
      if (map.isEmpty) return;

      final entries = map.entries.toList()
        ..sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );

      sheet.appendRow([ex.TextCellValue(title)]);
      sheet.appendRow([
        ex.TextCellValue('Nama'),
        ex.TextCellValue('Jumlah'),
        ex.TextCellValue('Total'),
      ]);

      for (final e in entries) {
        sheet.appendRow([
          ex.TextCellValue(e.key),
          ex.IntCellValue(e.value['count'] ?? 0),
          ex.IntCellValue(e.value['amount'] ?? 0),
        ]);
      }
      sheet.appendRow([ex.TextCellValue('')]);
    }

    writeBreakdown('BREAKDOWN METODE PEMBAYARAN', paymentBreakdown);
    writeBreakdown('BREAKDOWN STATUS PEMBAYARAN', statusBreakdown);
    writeBreakdown('BREAKDOWN KASIR', cashierBreakdown);

    if (excel.sheets.keys.contains('Sheet1') && excel.sheets.keys.length > 1) {
      excel.delete('Sheet1');
    }

    final bytes = excel.encode();
    if (bytes == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ Gagal membuat file Excel')),
      );
      return;
    }

    final baseName =
        'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }
}

class _FormatItem {
  final String value;
  final String label;
  const _FormatItem(this.value, this.label);
}
