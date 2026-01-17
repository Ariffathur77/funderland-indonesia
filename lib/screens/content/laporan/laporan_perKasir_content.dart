// lib/screens/content/laporan/laporan_per_kasir_content.dart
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

import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/models/transaction.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// ✅ timezone
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum ReportDateType { daily, range }

class LaporanPerKasirContent extends StatefulWidget {
  const LaporanPerKasirContent({super.key});

  @override
  State<LaporanPerKasirContent> createState() => _LaporanPerKasirContentState();
}

class _LaporanPerKasirContentState extends State<LaporanPerKasirContent> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedKasir; // wajib
  String _selectedFormat = 'PDF'; // PDF / EXCEL
  ReportDateType _reportDateType = ReportDateType.daily;

  DateTime? _selectedDate; // picker dianggap WIB
  DateTimeRange? _selectedDateRange; // picker dianggap WIB

  List<dynamic> _users = [];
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
  /// - kalau dt.isUtc => aman
  /// - kalau dt bukan UTC => anggap itu UTC (kasus API kirim tanpa "Z")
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

  String _fmtWib(DateTime dt, {String pattern = 'dd/MM/yyyy HH:mm'}) {
    return DateFormat(pattern, 'id_ID').format(_toWib(dt));
  }

  @override
  void initState() {
    super.initState();
    _jakarta(); // init tz lebih awal
    _loadUsers();
  }

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    if (_reportDateType == ReportDateType.range)
      return _selectedDateRange != null;
    return false;
  }

  Future<void> _loadUsers() async {
    try {
      final userRepository = context.read<UserRepository>();
      final allUsers = await userRepository.getUsers();

      _users = allUsers.where((user) {
        final role = user.role.toString().toLowerCase();
        return role.contains('kasir') || role.contains('cashier');
      }).toList();
    } catch (_) {
      _users = [];
    }
    if (mounted) setState(() {});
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
      ).add(const Duration(days: 1)); // inclusive end

      return items.where((t) {
        final dtWib = _toWib(t.transactionDate);
        return !dtWib.isBefore(startWib) && dtWib.isBefore(endWib);
      }).toList();
    }

    return items;
  }

  // =========================
  // PERIOD TEXT
  // =========================
  String _periodText() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      return 'Harian: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}';
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      return 'Periode: '
          '${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)}'
          ' - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}';
    }
    return '-';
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

  // =========================
  // GENERATE
  // =========================
  Future<void> _generateReport() async {
    if (_isLoading) return;

    final formOk = _formKey.currentState?.validate() ?? false;
    if (!formOk) return;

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

      var filtered = List<Transaction>.from(transactions);

      // filter kasir exact match (lower)
      final kasirLower = _selectedKasir!.trim().toLowerCase();
      filtered = filtered.where((t) {
        final cashier = (t.cashierName ?? '').trim().toLowerCase();
        return cashier == kasirLower;
      }).toList();

      // filter tanggal (WIB)
      filtered = _filterByDate(filtered);

      if (filtered.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data yang sesuai dengan filter'),
          ),
        );
        return;
      }

      final totalTransactions = filtered.length;
      final totalRevenue = filtered.fold<int>(
        0,
        (sum, t) => sum + (t.grandTotal ?? 0),
      );

      // summary per hari (WIB)
      final dateSummary = <String, Map<String, dynamic>>{};
      for (final t in filtered) {
        final wib = _toWib(t.transactionDate);
        final dayKey = DateFormat('yyyy-MM-dd').format(wib);

        dateSummary.putIfAbsent(dayKey, () {
          final d = tz.TZDateTime(_jakarta(), wib.year, wib.month, wib.day);
          return {'transactions': 0, 'revenue': 0, 'date': d};
        });

        dateSummary[dayKey]!['transactions'] =
            (dateSummary[dayKey]!['transactions'] as int) + 1;
        dateSummary[dayKey]!['revenue'] =
            (dateSummary[dayKey]!['revenue'] as int) + (t.grandTotal ?? 0);
      }

      // payment breakdown
      final paymentBreakdown = <String, Map<String, int>>{};
      for (final t in filtered) {
        final method = (t.paymentMethod ?? '').trim();
        if (method.isEmpty) continue;
        paymentBreakdown.putIfAbsent(method, () => {'count': 0, 'amount': 0});
        paymentBreakdown[method]!['count'] =
            (paymentBreakdown[method]!['count'] ?? 0) + 1;
        paymentBreakdown[method]!['amount'] =
            (paymentBreakdown[method]!['amount'] ?? 0) + (t.grandTotal ?? 0);
      }

      if (_selectedFormat == 'PDF') {
        await _exportPdf(
          data: filtered,
          dateSummary: dateSummary,
          paymentBreakdown: paymentBreakdown,
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          cashierName: _selectedKasir!,
        );
      } else {
        await _exportExcel(
          data: filtered,
          dateSummary: dateSummary,
          paymentBreakdown: paymentBreakdown,
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          cashierName: _selectedKasir!,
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
  // EXPORT PDF (WIB)
  // =========================
  Future<void> _exportPdf({
    required List<Transaction> data,
    required Map<String, Map<String, dynamic>> dateSummary,
    required Map<String, Map<String, int>> paymentBreakdown,
    required int totalTransactions,
    required int totalRevenue,
    required String cashierName,
  }) async {
    final pdf = pw.Document();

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
              'LAPORAN PENJUALAN PER KASIR',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Kasir: $cashierName',
            style: const pw.TextStyle(fontSize: 10),
          ),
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
                _summaryRowPdf('Total Transaksi', '$totalTransactions'),
                _summaryRowPdf(
                  'Total Pendapatan',
                  _currency.format(totalRevenue),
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
            _paymentTablePdf(paymentBreakdown),
            pw.SizedBox(height: 12),
          ],

          pw.Text(
            'PERFORMA HARIAN',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _dailyTablePdf(dateSummary),
          pw.SizedBox(height: 12),

          pw.Text(
            'DETAIL TRANSAKSI',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _transactionTablePdf(data),
        ],
      ),
    );

    final bytes = await pdf.save();

    final safeKasir = cashierName
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '')
        .replaceAll(' ', '_');
    final baseName =
        'laporan_kasir_${safeKasir}_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  pw.Widget _summaryRowPdf(String left, String right) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(left, style: const pw.TextStyle(fontSize: 9)),
        pw.Text(
          right,
          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        ),
      ],
    );
  }

  pw.Widget _cellPdf(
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
          fontSize: 8.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  pw.Widget _paymentTablePdf(Map<String, Map<String, int>> breakdown) {
    final entries = breakdown.entries.toList()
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
            _cellPdf('Metode', bold: true),
            _cellPdf('Jumlah', bold: true, align: pw.TextAlign.center),
            _cellPdf('Total', bold: true, align: pw.TextAlign.right),
          ],
        ),
        ...entries.map((e) {
          final count = e.value['count'] ?? 0;
          final amount = e.value['amount'] ?? 0;
          return pw.TableRow(
            children: [
              _cellPdf(e.key),
              _cellPdf('$count', align: pw.TextAlign.center),
              _cellPdf(_currency.format(amount), align: pw.TextAlign.right),
            ],
          );
        }),
      ],
    );
  }

  pw.Widget _dailyTablePdf(Map<String, Map<String, dynamic>> summary) {
    final entries = summary.entries.toList()
      ..sort(
        (a, b) => (a.value['date'] as DateTime).compareTo(
          b.value['date'] as DateTime,
        ),
      );

    return pw.Table(
      border: pw.TableBorder.all(width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(1),
        2: const pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey300),
          children: [
            _cellPdf('Tanggal', bold: true),
            _cellPdf('Transaksi', bold: true, align: pw.TextAlign.center),
            _cellPdf('Pendapatan', bold: true, align: pw.TextAlign.right),
          ],
        ),
        ...entries.map((e) {
          final d = e.value['date'] as DateTime;
          final trx = e.value['transactions'] as int;
          final rev = e.value['revenue'] as int;

          return pw.TableRow(
            children: [
              _cellPdf(DateFormat('dd/MM/yyyy', 'id_ID').format(d)),
              _cellPdf('$trx', align: pw.TextAlign.center),
              _cellPdf(_currency.format(rev), align: pw.TextAlign.right),
            ],
          );
        }),
      ],
    );
  }

  pw.Widget _transactionTablePdf(List<Transaction> data) {
    final headers = [
      'No',
      'Waktu (WIB)',
      'Customer',
      'Pembayaran',
      'Status',
      'Total',
    ];

    return pw.Table(
      border: pw.TableBorder.all(width: 0.5),
      columnWidths: {
        0: const pw.FixedColumnWidth(22),
        1: const pw.FixedColumnWidth(78),
        2: const pw.FlexColumnWidth(2),
        3: const pw.FlexColumnWidth(2),
        4: const pw.FixedColumnWidth(55),
        5: const pw.FixedColumnWidth(70),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey300),
          children: headers.map((h) => _cellPdf(h, bold: true)).toList(),
        ),
        ...data.asMap().entries.map((entry) {
          final i = entry.key + 1;
          final t = entry.value;

          final row = <String>[
            '$i',
            _fmtWib(t.transactionDate, pattern: 'dd/MM/yy HH:mm'),
            t.customerName ?? '-',
            t.paymentMethod ?? '-',
            t.paymentStatus.isEmpty ? '-' : t.paymentStatus,
            _currency.format(t.grandTotal ?? 0),
          ];

          return pw.TableRow(
            children: row.asMap().entries.map((c) {
              final idx = c.key;
              final val = c.value;
              return _cellPdf(
                val,
                align: idx == 0
                    ? pw.TextAlign.center
                    : (idx == 5 ? pw.TextAlign.right : pw.TextAlign.left),
              );
            }).toList(),
          );
        }),
      ],
    );
  }

  // =========================
  // EXPORT EXCEL (.xlsx)
  // =========================
  Future<void> _exportExcel({
    required List<Transaction> data,
    required Map<String, Map<String, dynamic>> dateSummary,
    required Map<String, Map<String, int>> paymentBreakdown,
    required int totalTransactions,
    required int totalRevenue,
    required String cashierName,
  }) async {
    final excel = ex.Excel.createExcel();

    // Sheet 1: Rekap
    final sh = excel['Rekap Kasir'];

    sh.appendRow([ex.TextCellValue('LAPORAN PENJUALAN PER KASIR')]);
    sh.appendRow([ex.TextCellValue('Kasir'), ex.TextCellValue(cashierName)]);
    sh.appendRow([
      ex.TextCellValue('Periode'),
      ex.TextCellValue(_periodText()),
    ]);
    sh.appendRow([
      ex.TextCellValue('Export (WIB)'),
      ex.TextCellValue(
        DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(_wibNow()),
      ),
    ]);
    sh.appendRow([ex.TextCellValue('')]);

    sh.appendRow([ex.TextCellValue('RINGKASAN')]);
    sh.appendRow([
      ex.TextCellValue('Total Transaksi'),
      ex.IntCellValue(totalTransactions),
    ]);
    sh.appendRow([
      ex.TextCellValue('Total Pendapatan'),
      ex.IntCellValue(totalRevenue),
    ]);
    sh.appendRow([ex.TextCellValue('')]);

    // Breakdown pembayaran
    if (paymentBreakdown.isNotEmpty) {
      final entries = paymentBreakdown.entries.toList()
        ..sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );

      sh.appendRow([ex.TextCellValue('BREAKDOWN METODE PEMBAYARAN')]);
      sh.appendRow([
        ex.TextCellValue('Metode'),
        ex.TextCellValue('Jumlah'),
        ex.TextCellValue('Total'),
      ]);
      for (final e in entries) {
        sh.appendRow([
          ex.TextCellValue(e.key),
          ex.IntCellValue(e.value['count'] ?? 0),
          ex.IntCellValue(e.value['amount'] ?? 0),
        ]);
      }
      sh.appendRow([ex.TextCellValue('')]);
    }

    // Performa harian
    if (dateSummary.isNotEmpty) {
      final entries = dateSummary.entries.toList()
        ..sort(
          (a, b) => (a.value['date'] as DateTime).compareTo(
            b.value['date'] as DateTime,
          ),
        );

      sh.appendRow([ex.TextCellValue('PERFORMA HARIAN')]);
      sh.appendRow([
        ex.TextCellValue('Tanggal'),
        ex.TextCellValue('Transaksi'),
        ex.TextCellValue('Pendapatan'),
      ]);
      for (final e in entries) {
        final d = e.value['date'] as DateTime;
        sh.appendRow([
          ex.TextCellValue(DateFormat('dd/MM/yyyy', 'id_ID').format(d)),
          ex.IntCellValue(e.value['transactions'] as int),
          ex.IntCellValue(e.value['revenue'] as int),
        ]);
      }
      sh.appendRow([ex.TextCellValue('')]);
    }

    // Sheet 2: Detail transaksi
    final detail = excel['Detail Transaksi'];
    detail.appendRow([
      ex.TextCellValue('No'),
      ex.TextCellValue('Waktu (WIB)'),
      ex.TextCellValue('Customer'),
      ex.TextCellValue('Pembayaran'),
      ex.TextCellValue('Status'),
      ex.TextCellValue('Total'),
    ]);

    for (var i = 0; i < data.length; i++) {
      final t = data[i];
      detail.appendRow([
        ex.IntCellValue(i + 1),
        ex.TextCellValue(_fmtWib(t.transactionDate, pattern: 'dd/MM/yy HH:mm')),
        ex.TextCellValue(t.customerName ?? '-'),
        ex.TextCellValue(t.paymentMethod ?? '-'),
        ex.TextCellValue(t.paymentStatus.isEmpty ? '-' : t.paymentStatus),
        ex.IntCellValue(t.grandTotal ?? 0),
      ]);
    }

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

    final safeKasir = cashierName
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '')
        .replaceAll(' ', '_');
    final baseName =
        'laporan_kasir_${safeKasir}_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  // =========================
  // UI
  // =========================
  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isTablet = ResponsiveHelper.isTablet(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    final double hPad = isDesktop ? 32 : (isTablet ? 24 : 16);
    final double vPad = isMobile ? 16 : 24;

    final double titleSize = isDesktop ? 28 : (isTablet ? 26 : 22);

    final content = SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Laporan Penjualan Per Kasir',
              style: GoogleFonts.poppins(
                fontSize: titleSize,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Pilih kasir dan tanggal/periode untuk generate laporan.',
              style: GoogleFonts.poppins(
                fontSize: sizes.caption,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 18),

            _sectionCard(
              sizes: sizes,
              title: 'Filter',
              child: _buildFormFields(isMobile: isMobile),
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
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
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

  Widget _buildFormFields({required bool isMobile}) {
    final kasirExists = _users.any((u) => u.name.toString() == _selectedKasir);

    final formatItems = const [
      _FormatItem('PDF', 'PDF'),
      _FormatItem('EXCEL', 'Excel (.xlsx)'),
    ];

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Kasir
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: kasirExists ? _selectedKasir : null,
          hint: const Text('Pilih seorang kasir'),
          validator: (value) => (value == null || value.trim().isEmpty)
              ? 'Kasir tidak boleh kosong'
              : null,
          onChanged: (value) => setState(() => _selectedKasir = value),
          items: _users
              .map(
                (user) => DropdownMenuItem<String>(
                  value: user.name.toString(),
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(
                      user.name.toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              )
              .toList(),
          selectedItemBuilder: (context) {
            return _users.map((user) {
              final name = user.name.toString();
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              );
            }).toList();
          },
          decoration: _dec(label: 'Pilih Kasir *'),
        ),

        const SizedBox(height: 14),

        // Format
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: _selectedFormat,
          onChanged: (value) =>
              setState(() => _selectedFormat = value ?? 'PDF'),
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
        ),

        const SizedBox(height: 14),

        // Tipe tanggal
        Text(
          'Tipe Laporan Tanggal',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        dateTypeSegment(),
        const SizedBox(height: 12),

        // Picker tanggal/range
        _buildDatePickerUi(),
      ],
    );
  }

  Widget _buildDatePickerUi() {
    String placeholderText = 'Belum dipilih';

    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      placeholderText = DateFormat(
        'd MMMM yyyy',
        'id_ID',
      ).format(_selectedDate!);
    } else if (_reportDateType == ReportDateType.range &&
        _selectedDateRange != null) {
      final start = DateFormat(
        'd MMM',
        'id_ID',
      ).format(_selectedDateRange!.start);
      final end = DateFormat(
        'd MMM yyyy',
        'id_ID',
      ).format(_selectedDateRange!.end);
      placeholderText = '$start - $end';
    }

    return InkWell(
      onTap: () async {
        if (_reportDateType == ReportDateType.daily) {
          final date = await showDatePicker(
            context: context,
            initialDate: _selectedDate ?? DateTime.now(),
            firstDate: DateTime(2020),
            lastDate: DateTime.now(),
          );
          if (date != null) setState(() => _selectedDate = date);
        } else {
          final range = await showDateRangePicker(
            context: context,
            firstDate: DateTime(2020),
            lastDate: DateTime.now(),
            initialDateRange: _selectedDateRange,
          );
          if (range != null) setState(() => _selectedDateRange = range);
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
                placeholderText,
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
}

class _FormatItem {
  final String value;
  final String label;
  const _FormatItem(this.value, this.label);
}
