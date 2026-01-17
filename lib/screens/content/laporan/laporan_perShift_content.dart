// lib/screens/content/laporan/laporan_per_shift_content.dart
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

import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// ✅ timezone
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class LaporanPerShiftContent extends StatefulWidget {
  const LaporanPerShiftContent({super.key});

  @override
  State<LaporanPerShiftContent> createState() => _LaporanPerShiftContentState();
}

class _LaporanPerShiftContentState extends State<LaporanPerShiftContent> {
  bool _includeKasir = false;
  bool _includeLokasi = false;

  String? _selectedKasir;

  // ✅ treat sebagai ID lokasi
  String? _selectedLokasi;

  String _selectedFormat = 'PDF'; // PDF / EXCEL
  DateTime? _startDate; // WIB (picker)
  DateTime? _endDate; // WIB (picker)

  List<dynamic> _users = [];
  List<dynamic> _locations = [];
  bool _isLoading = false;

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // =========================
  // ✅ TIMEZONE SAFE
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

  tz.TZDateTime _pickerToWib(DateTime dt) {
    return tz.TZDateTime(
      _jakarta(),
      dt.year,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
      dt.millisecond,
      dt.microsecond,
    );
  }

  String _fmtWibFromPicker(
    DateTime? dt, {
    String pattern = 'd MMM yyyy, HH:mm',
  }) {
    if (dt == null) return 'Belum dipilih';
    final wib = _pickerToWib(dt);
    return DateFormat(pattern, 'id_ID').format(wib);
  }

  tz.TZDateTime _wibNow() => _toWib(DateTime.now());

  @override
  void initState() {
    super.initState();
    _jakarta();
    _loadUsersAndLocations();
  }

  // =========================
  // INPUT DECORATION
  // =========================
  InputDecoration _dec({String? hint}) {
    return InputDecoration(
      hintText: hint,
      isDense: true,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  // =========================
  // LOAD MASTER
  // =========================
  Future<void> _loadUsersAndLocations() async {
    try {
      final userRepository = context.read<UserRepository>();
      final allUsers = await userRepository.getUsers();
      _users = allUsers.where((user) {
        final role = user.role.toString().toLowerCase();
        return role.contains('kasir') || role.contains('cashier');
      }).toList();

      final locationRepository = context.read<EventLocationRepository>();
      _locations = await locationRepository.getEventLocations();
    } catch (_) {
      _users = [];
      _locations = [];
    }

    if (mounted) setState(() {});
  }

  bool _isShiftValid() {
    if (_startDate == null || _endDate == null) return false;
    return !_endDate!.isBefore(_startDate!);
  }

  // =========================
  // LOCATION MAPPING
  // =========================
  String? _pickLocationIdFromTransaction(Transaction t) {
    try {
      final dynamic any = t as dynamic;

      final v1 = any.eventLocationId;
      if (v1 != null && v1.toString().trim().isNotEmpty) return v1.toString();

      final v2 = any.locationId;
      if (v2 != null && v2.toString().trim().isNotEmpty) return v2.toString();

      final v3 = any.lokasiId;
      if (v3 != null && v3.toString().trim().isNotEmpty) return v3.toString();

      final v4 = any.event_location_id;
      if (v4 != null && v4.toString().trim().isNotEmpty) return v4.toString();

      return null;
    } catch (_) {
      return null;
    }
  }

  String? _pickLocationNameFromTransaction(Transaction t) {
    try {
      final dynamic any = t as dynamic;

      final n1 = any.lokasiName;
      if (n1 != null && n1.toString().trim().isNotEmpty) return n1.toString();

      final n2 = any.locationName;
      if (n2 != null && n2.toString().trim().isNotEmpty) return n2.toString();

      final n3 = any.eventLocationName;
      if (n3 != null && n3.toString().trim().isNotEmpty) return n3.toString();

      final obj = any.eventLocation;
      if (obj != null) {
        final name = (obj.name ?? '').toString().trim();
        if (name.isNotEmpty) return name;
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  String _locationNameById(String? id) {
    if (id == null || id.trim().isEmpty) return '-';
    try {
      final found = _locations
          .where((e) => e.id.toString() == id.toString())
          .toList();
      if (found.isEmpty) return '-';
      return found.first.name.toString();
    } catch (_) {
      return '-';
    }
  }

  String _resolveLocationName(Transaction t) {
    final nameDirect = _pickLocationNameFromTransaction(t);
    if (nameDirect != null && nameDirect.trim().isNotEmpty) {
      return nameDirect.trim();
    }

    final id = _pickLocationIdFromTransaction(t);
    final nameById = _locationNameById(id);
    if (nameById.trim().isNotEmpty && nameById != '-') return nameById;

    return '-';
  }

  bool _matchLocation(Transaction t) {
    if (!_includeLokasi) return true;
    if ((_selectedLokasi ?? '').trim().isEmpty) return true;

    final targetId = _selectedLokasi!.trim();
    final trxLocId = _pickLocationIdFromTransaction(t);

    if (trxLocId == null || trxLocId.trim().isEmpty) return false;
    return trxLocId.trim() == targetId;
  }

  // =========================
  // MATCH FILTER (WIB)
  // =========================
  bool _matchShiftRange(Transaction t) {
    if (_startDate == null || _endDate == null) return true;

    final dtWib = _toWib(t.transactionDate);
    final startWib = _pickerToWib(_startDate!);
    final endWib = _pickerToWib(_endDate!);

    return !dtWib.isBefore(startWib) && !dtWib.isAfter(endWib);
  }

  bool _matchCashier(Transaction t) {
    if (!_includeKasir) return true;
    if (_selectedKasir == null || _selectedKasir!.trim().isEmpty) return true;

    return (t.cashierName ?? '').trim().toLowerCase() ==
        _selectedKasir!.trim().toLowerCase();
  }

  // =========================
  // GENERATE
  // =========================
  Future<void> _generateReport() async {
    if (_isLoading) return;

    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih waktu mulai dan selesai shift dulu.'),
        ),
      );
      return;
    }

    if (_endDate!.isBefore(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Waktu selesai tidak boleh lebih awal dari waktu mulai.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final bookingRepository = context.read<BookingRepository>();

      final startWib = _pickerToWib(_startDate!);
      final endWib = _pickerToWib(_endDate!);

      final transactions = await bookingRepository.getTransactions(
        startDate: startWib.toUtc(),
        endDate: endWib.toUtc(),
      );

      var filtered = List<Transaction>.from(transactions);
      filtered = filtered.where(_matchShiftRange).toList();
      filtered = filtered.where(_matchCashier).toList();
      filtered = filtered.where(_matchLocation).toList();

      if (filtered.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada data sesuai filter.')),
        );
        return;
      }

      final totalTransactions = filtered.length;
      final totalRevenue = filtered.fold<int>(
        0,
        (sum, t) => sum + (t.grandTotal ?? 0),
      );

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
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          paymentBreakdown: paymentBreakdown,
          startWib: startWib,
          endWib: endWib,
        );
      } else {
        await _exportExcel(
          data: filtered,
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          paymentBreakdown: paymentBreakdown,
          startWib: startWib,
          endWib: endWib,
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
      ).showSnackBar(SnackBar(content: Text('❌ Gagal membuat laporan: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // =========================
  // EXPORT PDF
  // =========================
  Future<void> _exportPdf({
    required List<Transaction> data,
    required int totalTransactions,
    required int totalRevenue,
    required Map<String, Map<String, int>> paymentBreakdown,
    required tz.TZDateTime startWib,
    required tz.TZDateTime endWib,
  }) async {
    final pdf = pw.Document();

    final cashierInfo = _includeKasir
        ? (_selectedKasir?.trim().isNotEmpty == true
              ? _selectedKasir!
              : 'Semua Kasir')
        : 'Tidak difilter';

    final lokasiInfo = _includeLokasi
        ? (_selectedLokasi?.trim().isNotEmpty == true
              ? _locationNameById(_selectedLokasi)
              : 'Semua Lokasi')
        : 'Tidak difilter';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginLeft: 30,
          marginRight: 30,
          marginTop: 30,
          marginBottom: 30,
        ),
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
              'LAPORAN PENJUALAN PER SHIFT',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Center(
            child: pw.Text(
              'Funderland Indonesia',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey700,
              ),
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'INFORMASI SHIFT',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Kasir: $cashierInfo',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  'Lokasi: $lokasiInfo',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  'Periode (WIB): '
                  '${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(startWib)}'
                  ' - ${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(endWib)}',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  'Export (WIB): ${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(_wibNow())}',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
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
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                _summaryRow('Total Transaksi', '$totalTransactions'),
                _summaryRow('Total Pendapatan', _currency.format(totalRevenue)),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          if (paymentBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN METODE PEMBAYARAN',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            _paymentTable(paymentBreakdown),
            pw.SizedBox(height: 10),
          ],
          pw.Text(
            'DETAIL TRANSAKSI',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _transactionTablePdf(data),
        ],
      ),
    );

    final bytes = await pdf.save();
    final baseName =
        'laporan_shift_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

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

  pw.Widget _transactionTablePdf(List<Transaction> data) {
    final headers = <String>[
      'No',
      'Waktu (WIB)',
      'Customer',
      if (_includeKasir) 'Kasir',
      if (_includeLokasi) 'Lokasi',
      'Pembayaran',
      'Status',
      'Total',
    ];

    return pw.Table(
      border: pw.TableBorder.all(width: 0.5),
      columnWidths: {
        0: const pw.FixedColumnWidth(22),
        1: const pw.FixedColumnWidth(80),
        2: const pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey300),
          children: headers
              .map(
                (h) => pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Text(
                    h,
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        ...data.asMap().entries.map((entry) {
          final i = entry.key + 1;
          final t = entry.value;

          final cells = <String>[
            '$i',
            DateFormat(
              'dd/MM/yy HH:mm',
              'id_ID',
            ).format(_toWib(t.transactionDate)),
            t.customerName ?? '-',
            if (_includeKasir) (t.cashierName ?? '-'),
            if (_includeLokasi) _resolveLocationName(t),
            t.paymentMethod ?? '-',
            (t.paymentStatus.isEmpty ? '-' : t.paymentStatus),
            _currency.format(t.grandTotal ?? 0),
          ];

          return pw.TableRow(
            children: cells
                .map(
                  (c) => pw.Padding(
                    padding: const pw.EdgeInsets.all(4),
                    child: pw.Text(c, style: const pw.TextStyle(fontSize: 7)),
                  ),
                )
                .toList(),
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
    required int totalTransactions,
    required int totalRevenue,
    required Map<String, Map<String, int>> paymentBreakdown,
    required tz.TZDateTime startWib,
    required tz.TZDateTime endWib,
  }) async {
    final excel = ex.Excel.createExcel();

    // Sheet utama
    final sheet = excel['Laporan Shift'];

    // Header info
    sheet.appendRow([ex.TextCellValue('LAPORAN PENJUALAN PER SHIFT')]);
    sheet.appendRow([ex.TextCellValue('Funderland Indonesia')]);
    sheet.appendRow([ex.TextCellValue('')]);

    sheet.appendRow([
      ex.TextCellValue('Periode (WIB)'),
      ex.TextCellValue(
        '${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(startWib)}'
        ' - ${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(endWib)}',
      ),
    ]);

    sheet.appendRow([
      ex.TextCellValue('Kasir'),
      ex.TextCellValue(
        _includeKasir
            ? (_selectedKasir?.trim().isNotEmpty == true
                  ? _selectedKasir!
                  : 'Semua Kasir')
            : 'Tidak difilter',
      ),
    ]);

    sheet.appendRow([
      ex.TextCellValue('Lokasi'),
      ex.TextCellValue(
        _includeLokasi
            ? (_selectedLokasi?.trim().isNotEmpty == true
                  ? _locationNameById(_selectedLokasi)
                  : 'Semua Lokasi')
            : 'Tidak difilter',
      ),
    ]);

    sheet.appendRow([
      ex.TextCellValue('Export (WIB)'),
      ex.TextCellValue(
        DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(_wibNow()),
      ),
    ]);

    sheet.appendRow([ex.TextCellValue('')]);

    // Ringkasan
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

    // Breakdown metode pembayaran
    if (paymentBreakdown.isNotEmpty) {
      sheet.appendRow([ex.TextCellValue('BREAKDOWN METODE PEMBAYARAN')]);
      sheet.appendRow([
        ex.TextCellValue('Metode'),
        ex.TextCellValue('Jumlah'),
        ex.TextCellValue('Total'),
      ]);

      final entries = paymentBreakdown.entries.toList()
        ..sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );

      for (final e in entries) {
        sheet.appendRow([
          ex.TextCellValue(e.key),
          ex.IntCellValue(e.value['count'] ?? 0),
          ex.IntCellValue(e.value['amount'] ?? 0),
        ]);
      }

      sheet.appendRow([ex.TextCellValue('')]);
    }

    // Detail transaksi
    sheet.appendRow([ex.TextCellValue('DETAIL TRANSAKSI')]);

    final headers = <ex.CellValue>[
      ex.TextCellValue('No'),
      ex.TextCellValue('Waktu (WIB)'),
      ex.TextCellValue('Customer'),
      if (_includeKasir) ex.TextCellValue('Kasir'),
      if (_includeLokasi) ex.TextCellValue('Lokasi'),
      ex.TextCellValue('Metode Bayar'),
      ex.TextCellValue('Status Bayar'),
      ex.TextCellValue('Total'),
    ];

    sheet.appendRow(headers);

    for (final entry in data.asMap().entries) {
      final i = entry.key + 1;
      final t = entry.value;

      final row = <ex.CellValue>[
        ex.IntCellValue(i),
        ex.TextCellValue(
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(_toWib(t.transactionDate)),
        ),
        ex.TextCellValue((t.customerName ?? '-').toString()),
        if (_includeKasir) ex.TextCellValue((t.cashierName ?? '-').toString()),
        if (_includeLokasi) ex.TextCellValue(_resolveLocationName(t)),
        ex.TextCellValue((t.paymentMethod ?? '-').toString()),
        ex.TextCellValue(
          (t.paymentStatus.isEmpty ? '-' : t.paymentStatus).toString(),
        ),
        ex.IntCellValue((t.grandTotal ?? 0)),
      ];

      sheet.appendRow(row);
    }

    // Remove sheet default "Sheet1" kalau ada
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
        'laporan_shift_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  // =========================
  // UI BUILDERS (✅ no overflow)
  // =========================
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

  Widget _buildKasirFilter() {
    final isKasirReady = _users.isNotEmpty;

    final items = _users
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
        .toList();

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
        if (_includeKasir && !isKasirReady)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Data kasir belum tersedia',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          DropdownButtonFormField<String>(
            isExpanded: true,
            value: _includeKasir ? _selectedKasir : null,
            hint: const Text('Pilih Kasir (Opsional)'),
            onChanged: _includeKasir
                ? (value) => setState(() => _selectedKasir = value)
                : null,
            items: items,
            selectedItemBuilder: (context) {
              return items.map((it) {
                final txt = (it.value ?? '').toString();
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    txt,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList();
            },
            decoration: _dec(hint: 'Pilih Kasir (Opsional)'),
          ),
      ],
    );
  }

  Widget _buildLokasiFilter() {
    final isLokasiReady = _locations.isNotEmpty;

    final items = _locations
        .map(
          (loc) => DropdownMenuItem<String>(
            value: loc.id.toString(), // ✅ ID
            child: SizedBox(
              width: double.infinity,
              child: Text(
                loc.name.toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        )
        .toList();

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
        if (_includeLokasi && !isLokasiReady)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Data lokasi belum tersedia',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          DropdownButtonFormField<String>(
            isExpanded: true,
            value: _includeLokasi ? _selectedLokasi : null,
            hint: const Text('Pilih Lokasi (Opsional)'),
            onChanged: _includeLokasi
                ? (value) => setState(() => _selectedLokasi = value)
                : null,
            items: items,
            selectedItemBuilder: (context) {
              return items.map((it) {
                final id = (it.value ?? '').toString();
                final label = _locationNameById(id);
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList();
            },
            decoration: _dec(hint: 'Pilih Lokasi (Opsional)'),
          ),
        const SizedBox(height: 6),
        if (_includeLokasi)
          const Text(
            'Note: Filter lokasi pakai ID. Jika transaksi tidak membawa id lokasi, maka dianggap tidak match.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
      ],
    );
  }

  Widget _buildFormatAndShiftTimeFilters(bool isDesktop) {
    final shiftTimeFilters = isDesktop
        ? Row(
            children: [
              Expanded(
                child: _buildDateTimePicker(
                  label: 'Waktu Mulai Shift (WIB)',
                  isStart: true,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: _buildDateTimePicker(
                  label: 'Waktu Selesai Shift (WIB)',
                  isStart: false,
                ),
              ),
            ],
          )
        : Column(
            children: [
              _buildDateTimePicker(
                label: 'Waktu Mulai Shift (WIB)',
                isStart: true,
              ),
              const SizedBox(height: 24),
              _buildDateTimePicker(
                label: 'Waktu Selesai Shift (WIB)',
                isStart: false,
              ),
            ],
          );

    final formatItems = const [
      DropdownMenuItem(value: 'PDF', child: Text('PDF')),
      DropdownMenuItem(value: 'EXCEL', child: Text('Excel (.xlsx)')),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Format Laporan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: _selectedFormat,
          items: formatItems
              .map(
                (it) => DropdownMenuItem<String>(
                  value: it.value,
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(
                      (it.child as Text).data ?? it.value!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              )
              .toList(),
          selectedItemBuilder: (context) {
            return formatItems.map((it) {
              final label = (it.child as Text).data ?? it.value!;
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList();
          },
          onChanged: (value) =>
              setState(() => _selectedFormat = value ?? 'PDF'),
          decoration: _dec(hint: 'Pilih Format'),
        ),
        const SizedBox(height: 24),
        shiftTimeFilters,
        if (_startDate != null && _endDate != null && !_isShiftValid())
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Waktu selesai harus >= waktu mulai.',
              style: TextStyle(color: Colors.red),
            ),
          ),
      ],
    );
  }

  Widget _buildDateTimePicker({required String label, required bool isStart}) {
    Future<void> pickDateTime() async {
      final current = (isStart ? _startDate : _endDate) ?? DateTime.now();

      final date = await showDatePicker(
        context: context,
        initialDate: current,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );
      if (date == null) return;

      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(current),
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
                    _fmtWibFromPicker(isStart ? _startDate : _endDate),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

  // =========================
  // MAIN BUILD
  // =========================
  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);
    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);

    final double hPad = isDesktop ? 32 : 16;
    final double vPad = isMobile ? 16 : 24;

    final content = SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Laporan Penjualan Per Shift',
            style: GoogleFonts.poppins(
              fontSize: isDesktop ? 28 : 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),

          isDesktop
              ? _buildDesktopOptionalFilters()
              : _buildMobileOptionalFilters(),

          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),

          _buildFormatAndShiftTimeFilters(isDesktop),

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
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: const Icon(Icons.download_for_offline_outlined),
                    ),
              label: Text(_isLoading ? 'Memuat...' : 'Download Laporan'),
              onPressed: (_isLoading || !_isShiftValid())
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
              borderRadius: BorderRadius.circular(sizes.radius),
            ),
            child: content,
          ),
        ),
      );
    }

    return content;
  }
}
