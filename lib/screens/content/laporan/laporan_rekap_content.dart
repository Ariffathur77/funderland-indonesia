// lib/screens/content/laporan/laporan_rekap_content.dart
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
  String _selectedFormat = 'PDF'; // PDF / CSV
  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;

  bool _isLoading = false;

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // ===== TZ Location cache (biar nggak getLocation berulang) =====
  late final tz.Location _jakarta;

  @override
  void initState() {
    super.initState();

    // Pastikan timezone sudah di-initialize di main.dart (lihat catatan bawah).
    _jakarta = tz.getLocation('Asia/Jakarta');
  }

  // =========================================================
  // ✅ TIMEZONE FIX (UTC -> WIB)
  // =========================================================

  /// Ini "obat" untuk kasus kamu:
  /// - API kirim waktu UTC tapi string tidak punya "Z/offset"
  /// - Flutter parse jadi local/naive => jam jadi 00:09 padahal itu UTC
  ///
  /// Maka:
  /// - Kalau dt.isUtc: aman, langsung convert
  /// - Kalau dt bukan UTC: kita anggap itu UTC (rebuild DateTime.utc dari komponennya)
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

    return tz.TZDateTime.from(utc, _jakarta);
  }

  String _fmtWib(DateTime dt, {String pattern = 'dd/MM/yyyy HH:mm'}) {
    final wib = _toWib(dt);
    return DateFormat(pattern, 'id_ID').format(wib);
  }

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    if (_reportDateType == ReportDateType.range)
      return _selectedDateRange != null;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Bloc di sini nggak dipakai untuk generate data (biar stabil),
    // tapi kamu boleh tetap wrap dengan BlocProvider di atas kalau file ini
    // berada di area yang sudah pakai Bloc.
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth > 800;

        final content = SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Laporan Rekap Penjualan',
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),

              _buildFormatAndDateFilters(),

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
                          child: const Icon(
                            Icons.download_for_offline_outlined,
                          ),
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
  }

  Widget _buildFormatAndDateFilters() {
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
              if (date != null) setState(() => _selectedDate = date);
            } else {
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                initialDateRange: _selectedDateRange,
              );
              if (range != null) setState(() => _selectedDateRange = range);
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
                Expanded(child: Text(placeholderText)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // =========================
  // FILTER DATE (WIB)
  // =========================
  List<Transaction> _filterByDate(List<Transaction> items) {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      // start/end dihitung di WIB (bukan local device)
      final startWib = tz.TZDateTime(
        _jakarta,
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
        _jakarta,
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
      );
      final endWib = tz.TZDateTime(
        _jakarta,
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
          content: Text(
            'Silakan pilih tanggal harian atau periode terlebih dahulu',
          ),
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

      var filtered = _filterByDate(transactions);

      if (filtered.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data yang sesuai dengan filter tanggal'),
          ),
        );
        return;
      }

      final totalTransactions = filtered.length;
      final totalRevenue = filtered.fold<int>(
        0,
        (sum, t) => sum + (t.grandTotal ?? 0),
      );

      // breakdown by payment method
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

      // breakdown by payment status
      final statusBreakdown = <String, Map<String, int>>{};
      for (final t in filtered) {
        final status = t.paymentStatus.trim().isEmpty
            ? 'UNKNOWN'
            : t.paymentStatus.trim();
        statusBreakdown.putIfAbsent(status, () => {'count': 0, 'amount': 0});
        statusBreakdown[status]!['count'] =
            (statusBreakdown[status]!['count'] ?? 0) + 1;
        statusBreakdown[status]!['amount'] =
            (statusBreakdown[status]!['amount'] ?? 0) + (t.grandTotal ?? 0);
      }

      // breakdown by cashier
      final cashierBreakdown = <String, Map<String, int>>{};
      for (final t in filtered) {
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
        await _exportCsv(
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          paymentBreakdown: paymentBreakdown,
          statusBreakdown: statusBreakdown,
          cashierBreakdown: cashierBreakdown,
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
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // =========================
  // EXPORT PDF (UNIVERSAL)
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
            'Export: ${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(DateTime.now())}',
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
        'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(_toWib(DateTime.now()))}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  // =========================
  // EXPORT CSV (UNIVERSAL)
  // =========================
  Future<void> _exportCsv({
    required int totalTransactions,
    required int totalRevenue,
    required Map<String, Map<String, int>> paymentBreakdown,
    required Map<String, Map<String, int>> statusBreakdown,
    required Map<String, Map<String, int>> cashierBreakdown,
  }) async {
    final sb = StringBuffer();

    sb.writeln('LAPORAN REKAP PENJUALAN');
    sb.writeln('Periode,${_csv(_periodText())}');
    sb.writeln(
      'Export (WIB),${_csv(_fmtWib(DateTime.now(), pattern: 'dd/MM/yyyy HH:mm:ss'))}',
    );
    sb.writeln('Total Transaksi,$totalTransactions');
    sb.writeln('Total Pendapatan,${_csv(_currency.format(totalRevenue))}');
    sb.writeln('');

    void writeBreakdown(String title, Map<String, Map<String, int>> map) {
      final entries = map.entries.toList()
        ..sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );

      sb.writeln(title);
      sb.writeln('Nama,Jumlah,Total');
      for (final e in entries) {
        final count = e.value['count'] ?? 0;
        final amount = e.value['amount'] ?? 0;
        sb.writeln('${_csv(e.key)},$count,${_csv(_currency.format(amount))}');
      }
      sb.writeln('');
    }

    if (paymentBreakdown.isNotEmpty)
      writeBreakdown('BREAKDOWN METODE PEMBAYARAN', paymentBreakdown);
    if (statusBreakdown.isNotEmpty)
      writeBreakdown('BREAKDOWN STATUS PEMBAYARAN', statusBreakdown);
    if (cashierBreakdown.isNotEmpty)
      writeBreakdown('BREAKDOWN KASIR', cashierBreakdown);

    final baseName =
        'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
    final bytes = utf8.encode(sb.toString());

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'csv',
      mimeType: MimeType.csv,
    );
  }

  String _csv(String v) => '"${v.replaceAll('"', '""')}"';
}
