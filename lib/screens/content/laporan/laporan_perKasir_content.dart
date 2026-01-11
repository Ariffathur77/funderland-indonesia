// lib/screens/content/laporan/laporan_per_kasir_content.dart
// ignore_for_file: file_names, deprecated_member_use

import 'dart:convert';
import 'dart:typed_data';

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

// timezone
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
  String _selectedFormat = 'PDF'; // PDF / CSV
  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;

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

  String _fmtWib(DateTime dt, {String pattern = 'dd/MM/yyyy HH:mm'}) {
    return DateFormat(pattern, 'id_ID').format(_toWib(dt));
  }

  tz.TZDateTime _wibNow() => _toWib(DateTime.now());

  @override
  void initState() {
    super.initState();
    // init tz lebih awal biar aman
    _jakarta();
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
      // start/end dihitung WIB (Asia/Jakarta)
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

      // end inclusive => +1 hari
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

  // =========================
  // GENERATE
  // =========================
  Future<void> _generateReport() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) return;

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

      // ambil semua transaksi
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

      // filter kasir (exact match, lower)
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

      if (_selectedFormat == 'PDF') {
        await _exportPdf(
          data: filtered,
          dateSummary: dateSummary,
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          cashierName: _selectedKasir!,
        );
      } else {
        await _exportCsv(
          data: filtered,
          dateSummary: dateSummary,
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          cashierName: _selectedKasir!,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ ${_selectedFormat.toUpperCase()} berhasil disimpan / didownload',
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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

  // =========================
  // EXPORT PDF (WIB)
  // =========================
  Future<void> _exportPdf({
    required List<Transaction> data,
    required Map<String, Map<String, dynamic>> dateSummary,
    required int totalTransactions,
    required int totalRevenue,
    required String cashierName,
  }) async {
    final pdf = pw.Document();

    // payment breakdown
    final paymentBreakdown = <String, Map<String, int>>{};
    for (final t in data) {
      final method = (t.paymentMethod ?? '').trim();
      if (method.isEmpty) continue;

      paymentBreakdown.putIfAbsent(method, () => {'count': 0, 'amount': 0});
      paymentBreakdown[method]!['count'] =
          (paymentBreakdown[method]!['count'] ?? 0) + 1;
      paymentBreakdown[method]!['amount'] =
          (paymentBreakdown[method]!['amount'] ?? 0) + (t.grandTotal ?? 0);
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
            'Export (WIB): ${_fmtWib(DateTime.now(), pattern: 'dd/MM/yyyy HH:mm:ss')}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Divider(),
          pw.SizedBox(height: 8),

          // Ringkasan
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
                _summaryRow('Total Transaksi', '$totalTransactions'),
                _summaryRow('Total Pendapatan', _currency.format(totalRevenue)),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Breakdown pembayaran
          if (paymentBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN METODE PEMBAYARAN',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            _paymentTable(paymentBreakdown),
            pw.SizedBox(height: 12),
          ],

          // Performa harian
          pw.Text(
            'PERFORMA HARIAN',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _dailyTable(dateSummary),
          pw.SizedBox(height: 12),

          // Detail transaksi
          pw.Text(
            'DETAIL TRANSAKSI',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _transactionTable(data),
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

  pw.Widget _summaryRow(String left, String right) {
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

  pw.Widget _paymentTable(Map<String, Map<String, int>> breakdown) {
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
            _cell('Metode', bold: true),
            _cell('Jumlah', bold: true, align: pw.TextAlign.center),
            _cell('Total', bold: true, align: pw.TextAlign.right),
          ],
        ),
        ...entries.map((e) {
          final method = e.key;
          final count = e.value['count'] ?? 0;
          final amount = e.value['amount'] ?? 0;
          return pw.TableRow(
            children: [
              _cell(method),
              _cell('$count', align: pw.TextAlign.center),
              _cell(_currency.format(amount), align: pw.TextAlign.right),
            ],
          );
        }),
      ],
    );
  }

  pw.Widget _dailyTable(Map<String, Map<String, dynamic>> summary) {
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
            _cell('Tanggal', bold: true),
            _cell('Transaksi', bold: true, align: pw.TextAlign.center),
            _cell('Pendapatan', bold: true, align: pw.TextAlign.right),
          ],
        ),
        ...entries.map((e) {
          final d = e.value['date'] as DateTime;
          final trx = e.value['transactions'] as int;
          final rev = e.value['revenue'] as int;

          return pw.TableRow(
            children: [
              _cell(DateFormat('dd/MM/yyyy', 'id_ID').format(d)),
              _cell('$trx', align: pw.TextAlign.center),
              _cell(_currency.format(rev), align: pw.TextAlign.right),
            ],
          );
        }),
      ],
    );
  }

  pw.Widget _transactionTable(List<Transaction> data) {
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
        1: const pw.FixedColumnWidth(76),
        2: const pw.FlexColumnWidth(2),
        3: const pw.FlexColumnWidth(2),
        4: const pw.FixedColumnWidth(55),
        5: const pw.FixedColumnWidth(70),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey300),
          children: headers.map((h) => _cell(h, bold: true)).toList(),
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
            children: row.asMap().entries.map((cell) {
              return _cell(
                cell.value,
                align: cell.key == 0
                    ? pw.TextAlign.center
                    : (cell.key == 5 ? pw.TextAlign.right : pw.TextAlign.left),
              );
            }).toList(),
          );
        }),
      ],
    );
  }

  pw.Widget _cell(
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

  // =========================
  // EXPORT CSV (WIB)
  // =========================
  Future<void> _exportCsv({
    required List<Transaction> data,
    required Map<String, Map<String, dynamic>> dateSummary,
    required int totalTransactions,
    required int totalRevenue,
    required String cashierName,
  }) async {
    final sb = StringBuffer();

    sb.writeln('LAPORAN PENJUALAN PER KASIR');
    sb.writeln('Kasir,${_csv(cashierName)}');
    sb.writeln(_csv(_periodText()));
    sb.writeln(
      'Export (WIB),${_csv(_fmtWib(DateTime.now(), pattern: 'dd/MM/yyyy HH:mm:ss'))}',
    );
    sb.writeln('Total Transaksi,$totalTransactions');
    sb.writeln('Total Pendapatan,${_csv(_currency.format(totalRevenue))}');
    sb.writeln('');

    sb.writeln('PERFORMA HARIAN');
    sb.writeln('Tanggal,Transaksi,Pendapatan');

    final entries = dateSummary.entries.toList()
      ..sort(
        (a, b) => (a.value['date'] as DateTime).compareTo(
          b.value['date'] as DateTime,
        ),
      );

    for (final e in entries) {
      final d = e.value['date'] as DateTime;
      sb.writeln(
        '${_csv(DateFormat('dd/MM/yyyy', 'id_ID').format(d))},'
        '${e.value['transactions']},'
        '${_csv(_currency.format(e.value['revenue']))}',
      );
    }

    sb.writeln('');
    sb.writeln('DETAIL TRANSAKSI');
    sb.writeln('No,Waktu (WIB),Customer,Pembayaran,Status,Total');

    for (var i = 0; i < data.length; i++) {
      final t = data[i];
      sb.writeln(
        '${i + 1},'
        '${_csv(_fmtWib(t.transactionDate, pattern: 'dd/MM/yy HH:mm'))},'
        '${_csv(t.customerName ?? '-')},'
        '${_csv(t.paymentMethod ?? '-')},'
        '${_csv(t.paymentStatus.isEmpty ? '-' : t.paymentStatus)},'
        '${_csv(_currency.format(t.grandTotal ?? 0))}',
      );
    }

    final safeKasir = cashierName
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '')
        .replaceAll(' ', '_');
    final baseName =
        'laporan_kasir_${safeKasir}_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    final bytes = utf8.encode(sb.toString());

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'csv',
      mimeType: MimeType.csv,
    );
  }

  String _csv(String v) => '"${v.replaceAll('"', '""')}"';

  // =========================
  // UI
  // =========================
  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 800;

    final content = SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Laporan Penjualan Per Kasir',
              style: GoogleFonts.poppins(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            _buildFormFields(),
            const SizedBox(height: 32),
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
                label: Text(_isLoading ? 'Memuat...' : 'Download Laporan'),
                onPressed: (_isLoading || !_isDateSelected())
                    ? null
                    : _generateReport,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold),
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
              borderRadius: BorderRadius.circular(12),
            ),
            child: content,
          ),
        ),
      );
    }

    return content;
  }

  Widget _buildFormFields() {
    final kasirExists = _users.any((u) => u.name.toString() == _selectedKasir);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pilih Kasir *',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: kasirExists ? _selectedKasir : null,
          hint: const Text('Pilih seorang kasir'),
          validator: (value) => (value == null || value.isEmpty)
              ? 'Kasir tidak boleh kosong'
              : null,
          onChanged: (value) => setState(() => _selectedKasir = value),
          items: _users
              .map(
                (user) => DropdownMenuItem<String>(
                  value: user.name.toString(),
                  child: Text(user.name.toString()),
                ),
              )
              .toList(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 24),

        Text(
          'Format Laporan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _selectedFormat,
          onChanged: (value) =>
              setState(() => _selectedFormat = value ?? 'PDF'),
          items: const ['PDF', 'CSV']
              .map(
                (format) =>
                    DropdownMenuItem(value: format, child: Text(format)),
              )
              .toList(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 24),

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
              _selectedDate = null;
              _selectedDateRange = null;
            });
          },
        ),
        const SizedBox(height: 16),
        if (_reportDateType == ReportDateType.daily)
          _buildDatePicker('Pilih Tanggal')
        else
          _buildDatePicker('Pilih Range Tanggal'),
      ],
    );
  }

  Widget _buildDatePicker(String label) {
    String text = 'Belum dipilih';

    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      text = DateFormat('d MMMM yyyy', 'id_ID').format(_selectedDate!);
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
      text = '$start - $end';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            if (_reportDateType == ReportDateType.daily) {
              final date = await showDatePicker(
                context: context,
                initialDate: _selectedDate ?? DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (date != null) {
                setState(() {
                  _selectedDate = date;
                  _selectedDateRange = null;
                });
              }
            } else {
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                initialDateRange:
                    _selectedDateRange ??
                    DateTimeRange(
                      start: DateTime.now().subtract(const Duration(days: 30)),
                      end: DateTime.now(),
                    ),
              );
              if (range != null) {
                setState(() {
                  _selectedDateRange = range;
                  _selectedDate = null;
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
                Expanded(child: Text(text)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
