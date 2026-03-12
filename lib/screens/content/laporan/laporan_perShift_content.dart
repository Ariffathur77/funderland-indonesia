// lib/screens/content/laporan/laporan_per_shift_content.dart
// ignore_for_file: file_names, deprecated_member_use

import 'dart:developer' as developer;
import 'dart:typed_data';
import 'dart:developer' show debugPrint;

import 'package:excel/excel.dart' as ex;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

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

  tz.TZDateTime _toWib(DateTime? dt) {
    if (dt == null) {
      return tz.TZDateTime.now(_jakarta());
    }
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

  // =========================
  // ✅ CHECK USER ROLE - For filter visibility
  // =========================
  bool _isAdminOrSuperadmin() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        final roleName = authState.user.role.name.toLowerCase();
        return roleName.contains('admin') || roleName.contains('superadmin');
      }
    } catch (_) {}
    return false;
  }

  // =========================
  // ✅ GET CURRENT USER LOCATION - For kasir report
  // =========================
  String _getCurrentUserLocationName() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        final user = authState.user;
        // Use currentLocation first
        if (user.currentLocation != null) {
          return user.currentLocation!.name.toString();
        }
        // Fallback to first accessible location
        if (user.accessibleLocations != null &&
            user.accessibleLocations!.isNotEmpty) {
          return user.accessibleLocations!.first.name.toString();
        }
      }
    } catch (_) {}
    return '-';
  }

  @override
  void initState() {
    super.initState();
    _jakarta();
    // ✅ Auto-enable kasir filter saat pertama kali dibuka
    _includeKasir = true;
    _loadUsersAndLocations();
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
    if (!_endDate!.isAfter(_startDate!)) return false;
    // ✅ Also check 30-day period limit
    final diff = _endDate!.difference(_startDate!).inDays;
    if (diff > 30) return false;
    return true;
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
    } catch (e) {
      return null;
    }
  }

  String? _pickLocationNameFromTransaction(Transaction t) {
    // ✅ Use the Transaction model's built-in lokasiName getter
    // This getter already handles multiple fallback sources
    final name = t.lokasiName;

    if (name != null && name.trim().isNotEmpty && name != '-') {
      return name.trim();
    }
    return null;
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

    if (nameById.trim().isNotEmpty && nameById != '-') {
      return nameById;
    }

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
    if (t.transactionDate == null) return false;

    try {
      final dtWib = _toWib(t.transactionDate);
      final startWib = _pickerToWib(_startDate!);
      final endWib = _pickerToWib(_endDate!);

      return !dtWib.isBefore(startWib) && !dtWib.isAfter(endWib);
    } catch (e) {
      return false;
    }
  }

  bool _matchCashier(Transaction t) {
    if (!_includeKasir) return true;
    if (_selectedKasir == null || _selectedKasir!.trim().isEmpty) return true;

    return (t.cashierName ?? '').trim().toLowerCase() ==
        _selectedKasir!.trim().toLowerCase();
  }

  // =========================
  // ✅ 30-DAY PERIOD VALIDATION
  // =========================
  String _getPeriodValidationMessage() {
    if (_startDate == null || _endDate == null) return '';
    final diff = _endDate!.difference(_startDate!).inDays;
    if (diff > 30) {
      return '❌ Periode maksimal 30 hari (saat ini $diff hari)';
    }
    return '';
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

    // ✅ BATAS MAKSIMAL 30 HARI
    final diff = _endDate!.difference(_startDate!).inDays;
    if (diff > 30) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ Export PDF maksimal hanya 30 hari')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final bookingRepository = context.read<BookingRepository>();

      final startWib = _pickerToWib(_startDate!);
      final endWib = _pickerToWib(_endDate!);

      // ✅ Use /transactions/paid endpoint as requested
      final transactions = await bookingRepository.getPaidTransactions(
        limit: 10000,
      );

      var filtered = List<Transaction>.from(transactions);
      filtered = filtered.where(_matchShiftRange).toList();
      filtered = filtered.where(_matchCashier).toList();
      filtered = filtered.where(_matchLocation).toList();
      // ✅ Filter only PAID transactions
      filtered = filtered.where((t) {
        final status = (t.paymentStatus ?? '').trim().toUpperCase();
        return status == 'PAID' || status == 'LUNAS' || status == 'SUCCESS';
      }).toList();

      if (filtered.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada data sesuai filter.')),
        );
        setState(() => _isLoading = false);
        return;
      }

      const maxRows = 2000;
      if (filtered.length > maxRows) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '❌ Terlalu banyak data (${filtered.length} row). Maksimal $maxRows row per export.',
            ),
          ),
        );
        setState(() => _isLoading = false);
        return;
      }

      final totalTransactions = filtered.length;
      final totalRevenue = filtered.fold<int>(
        0,
        (sum, t) => sum + (t.grandTotal ?? 0),
      );

      // ✅ Calculate add-ons total
      final totalAddOns = _calculateAddOnsTotal(filtered);

      // ✅ Get current logged in cashier name
      final currentCashierName = _getCurrentCashierName();

      final paymentBreakdown = <String, Map<String, int>>{};
      for (final t in filtered) {
        // ✅ Use normalized payment method for consistent breakdown
        final method = _normalizePaymentMethod(t.paymentMethod);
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
          totalAddOns: totalAddOns,
          currentCashierName: currentCashierName,
          paymentBreakdown: paymentBreakdown,
          startWib: startWib,
          endWib: endWib,
        );
      } else {
        await _exportExcel(
          data: filtered,
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          totalAddOns: totalAddOns,
          currentCashierName: currentCashierName,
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
  // PDF FONT - Using Helvetica for faster rendering
  // =========================
  pw.Font _getPdfFont({bool bold = false}) {
    return bold ? pw.Font.helveticaBold() : pw.Font.helvetica();
  }

  // Simple currency formatter
  String _formatCurrency(int amount) {
    if (amount == 0) return 'Rp 0';

    final str = amount.abs().toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      if (count > 0 && count % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
      count++;
    }
    final result = buffer.toString().split('').reversed.join();
    return amount < 0 ? 'Rp -$result' : 'Rp $result';
  }

  // =========================
  // ✅ NORMALIZE PAYMENT METHOD - Keep individual methods, don't group
  // =========================
  String _normalizePaymentMethod(String? method) {
    final s = (method ?? '').trim();
    if (s.isEmpty) return '';

    // Check for TUNAI/CASH
    final upper = s.toUpperCase();
    if (upper == 'CASH' || upper == 'TUNAI' || upper == 'KAS') {
      return 'TUNAI';
    }

    // Return original method (keep QRIS, GOPAY, CREDIT CARD, MIDTRANS, etc. as separate)
    return s;
  }

  // =========================
  // ✅ GET CURRENT LOGGED IN USER
  // =========================

  /// Get current logged in cashier name from AuthBloc
  String _getCurrentCashierName() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        final user = authState.user;
        final name = (user.name ?? '').trim();
        if (name.isNotEmpty) return name;
        return (user.username ?? '').trim();
      }
    } catch (_) {}
    return '-';
  }

  // =========================
  // ✅ ADD-ONS CALCULATION
  // =========================

  /// Calculate total add-ons from transactions
  int _calculateAddOnsTotal(List<Transaction> data) {
    int total = 0;
    for (final t in data) {
      total += t.addOnsTotal;
    }
    return total;
  }

  // =========================
  // ✅ TICKET HELPERS - Tiket Utama & Pendamping
  // =========================

  /// Extract main ticket (tiket utama) from transaction
  Map<String, dynamic>? _extractMainTicket(Transaction t) {
    // Priority 1: Use qty field directly from Transaction model
    if (t.qty != null && t.qty! > 0) {
      String ticketName = 'Tiket Utama';
      int price = 0;

      if (t.details.isNotEmpty) {
        final detail = t.details.first;
        ticketName = detail.saleEvent?.name ?? 'Tiket Utama';
        price = detail.priceAtTransaction;
        if (price == 0 && detail.total > 0 && detail.qty > 0) {
          price = detail.total ~/ detail.qty;
        }
      }

      return {
        'name': ticketName,
        'qty': t.qty,
        'price': price,
        'total': (t.qty! * price),
      };
    }

    // Priority 2: Fallback to details
    if (t.details.isNotEmpty) {
      for (final detail in t.details) {
        if (detail.qty > 0) {
          return {
            'name': detail.saleEvent?.name ?? 'Tiket Utama',
            'qty': detail.qty,
            'price': detail.priceAtTransaction,
            'total': detail.total > 0
                ? detail.total
                : (detail.qty * detail.priceAtTransaction),
          };
        }
      }
    }

    return null;
  }

  /// Extract companion tickets (tiket pendamping) from transaction
  List<Map<String, dynamic>> _extractCompanionTickets(Transaction t) {
    final out = <Map<String, dynamic>>[];

    // Priority 1: Use companionQty field directly from Transaction model
    if (t.companionQty != null && t.companionQty! > 0) {
      String ticketName = 'Tiket Pendamping';
      int price = 0;

      if (t.details.isNotEmpty) {
        final detail = t.details.first;
        ticketName = '${detail.saleEvent?.name ?? 'Tiket'} Pendamping';
        price = detail.companionPriceAtTransaction;
        if (price == 0 &&
            detail.total > 0 &&
            (detail.qty + detail.companionQty) > 0) {
          final mainTotal = detail.qty * detail.priceAtTransaction;
          if (detail.total > mainTotal) {
            price = (detail.total - mainTotal) ~/ detail.companionQty;
          }
        }
      }

      out.add({
        'name': ticketName,
        'qty': t.companionQty,
        'price': price,
        'total': (t.companionQty! * price),
      });
    }

    // Priority 2: Fallback to details companionQty
    if (out.isEmpty && t.details.isNotEmpty) {
      for (final detail in t.details) {
        if (detail.companionQty > 0) {
          out.add({
            'name': '${detail.saleEvent?.name ?? 'Tiket'} Pendamping',
            'qty': detail.companionQty,
            'price': detail.companionPriceAtTransaction,
            'total': detail.total > 0
                ? detail.total
                : (detail.companionQty * detail.companionPriceAtTransaction),
          });
        }
      }
    }

    return out;
  }

  /// Get ticket name from ticket map
  String _ticketName(Map<String, dynamic>? ticket) {
    if (ticket == null) return '-';
    return (ticket['name'] ??
            ticket['ticket_name'] ??
            ticket['event_ticket_name'] ??
            '-')
        .toString()
        .trim();
  }

  /// Get ticket quantity from ticket map
  int _ticketQty(Map<String, dynamic>? ticket) {
    if (ticket == null) return 0;
    final v = ticket['qty'] ?? ticket['quantity'] ?? 1;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  // =========================
  // ✅ FILTER BY PAYMENT METHOD
  // =========================
  List<Transaction> _filterByPaymentMethod(
    List<Transaction> data,
    String method,
  ) {
    return data
        .where((t) => _normalizePaymentMethod(t.paymentMethod ?? '') == method)
        .toList();
  }

  // =========================
  // ✅ BUILD PAYMENT TABLE
  // =========================

  // Helper for table cell
  pw.Widget _buildTableCell(
    String text, {
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(3),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 7,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
        textAlign: align,
      ),
    );
  }

  pw.Widget _buildPaymentTable({
    required String title,
    required List<Transaction> rows,
    required int startIndex,
    String? fixedLocation, // Optional: use fixed location for all rows
  }) {
    if (rows.isEmpty) {
      return pw.Container();
    }

    // Limit rows per table to prevent TooManyPagesException
    const maxRowsPerTable = 100;
    final displayRows = rows.length > maxRowsPerTable
        ? rows.sublist(0, maxRowsPerTable)
        : rows;

    // Build table data
    final tableData = <List<String>>[];
    for (int idx = 0; idx < displayRows.length; idx++) {
      final t = displayRows[idx];

      // Skip rows with null transactionDate
      if (t.transactionDate == null) continue;

      try {
        final wibDateTime = _toWib(t.transactionDate);

        // Extract ticket information
        final mainTicket = _extractMainTicket(t);
        final companionTickets = _extractCompanionTickets(t);

        final mainTicketName = _ticketName(mainTicket);
        final mainTicketQty = _ticketQty(mainTicket);

        final companionTicketStr = companionTickets.isEmpty
            ? '-'
            : companionTickets.map((t) => _ticketName(t)).join(', ');

        final companionTicketQty = companionTickets.fold<int>(
          0,
          (sum, t) => sum + _ticketQty(t),
        );

        tableData.add([
          DateFormat('dd/MM/yyyy').format(wibDateTime),
          DateFormat('HH:mm:ss').format(wibDateTime),
          (t.eventName ?? '-').toString(),
          mainTicketName == '-' ? '-' : mainTicketName,
          mainTicketQty > 0 ? '$mainTicketQty' : '-',
          companionTicketStr,
          companionTicketQty > 0 ? '$companionTicketQty' : '-',
          t.cashierName ?? '-',
          fixedLocation ?? _resolveLocationName(t),
          _formatCurrency(t.grandTotal ?? 0),
        ]);
      } catch (e) {
        // Skip row if date conversion fails
        continue;
      }
    }

    if (tableData.isEmpty) {
      return pw.Container();
    }

    final headers = [
      'Tanggal',
      'Jam',
      'Event',
      'Tiket Utama',
      'Jml',
      'Tiket Pendamping',
      'Jml',
      'Kasir',
      'Lokasi',
      'Total',
    ];

    // Calculate totals
    final totalAmount = displayRows.fold<int>(
      0,
      (sum, t) => sum + (t.grandTotal ?? 0),
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 10),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey800,
                ),
              ),
              pw.Text(
                '${displayRows.length} transaksi${rows.length > maxRowsPerTable ? ' (ditampilkan $maxRowsPerTable)' : ''} | Total: ${_formatCurrency(totalAmount)}',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey800,
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 6),
        // Use pw.Table instead of TableHelper for better stability
        pw.Table(
          border: pw.TableBorder.all(width: 0.5),
          columnWidths: {
            0: const pw.FlexColumnWidth(1.8),
            1: const pw.FlexColumnWidth(1.8),
            2: const pw.FlexColumnWidth(2.5),
            3: const pw.FlexColumnWidth(2.5),
            4: const pw.FlexColumnWidth(1.2),
            5: const pw.FlexColumnWidth(2.5),
            6: const pw.FlexColumnWidth(1.2),
            7: const pw.FlexColumnWidth(2),
            8: const pw.FlexColumnWidth(2),
            9: const pw.FlexColumnWidth(2),
          },
          children: [
            // Header row
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey300),
              children: [
                _buildTableCell('Tanggal', bold: true),
                _buildTableCell('Jam', bold: true),
                _buildTableCell('Event', bold: true),
                _buildTableCell('Tiket Utama', bold: true),
                _buildTableCell('Jml', bold: true),
                _buildTableCell('Tiket Pendamping', bold: true),
                _buildTableCell('Jml', bold: true),
                _buildTableCell('Kasir', bold: true),
                _buildTableCell('Lokasi', bold: true),
                _buildTableCell('Total', bold: true, align: pw.TextAlign.right),
              ],
            ),
            // Data rows
            ...tableData.map(
              (row) => pw.TableRow(
                children: [
                  _buildTableCell(row[0]),
                  _buildTableCell(row[1]),
                  _buildTableCell(row[2]),
                  _buildTableCell(row[3]),
                  _buildTableCell(row[4], align: pw.TextAlign.center),
                  _buildTableCell(row[5]),
                  _buildTableCell(row[6], align: pw.TextAlign.center),
                  _buildTableCell(row[7]),
                  _buildTableCell(row[8]),
                  _buildTableCell(row[9], align: pw.TextAlign.right),
                ],
              ),
            ),
          ],
        ),
        if (rows.length > maxRowsPerTable)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Text(
              '... dan ${rows.length - maxRowsPerTable} transaksi lainnya (maksimal $maxRowsPerTable ditampilkan)',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          ),
      ],
    );
  }

  // =========================
  // EXPORT PDF - Simplified for better reliability
  // =========================
  Future<void> _exportPdf({
    required List<Transaction> data,
    required int totalTransactions,
    required int totalRevenue,
    required int totalAddOns,
    required String currentCashierName,
    required Map<String, Map<String, int>> paymentBreakdown,
    required tz.TZDateTime startWib,
    required tz.TZDateTime endWib,
  }) async {
    try {
      // Show progress indicator
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 16),
                Text('Membuat PDF...'),
              ],
            ),
            duration: Duration(seconds: 1),
          ),
        );
      }

      // Use Helvetica font for better PDF rendering
      final pdfFont = pw.Font.helvetica();
      final pdf = pw.Document(
        compress: true,
        theme: pw.ThemeData(defaultTextStyle: pw.TextStyle(font: pdfFont)),
      );

      // ✅ Get current user location for kasir
      final currentUserLocation = _getCurrentUserLocationName();

      final cashierInfo = _includeKasir
          ? (_selectedKasir?.trim().isNotEmpty == true
                ? _selectedKasir!
                : currentCashierName)
          : 'Tidak difilter';

      // For lokasi: if user is kasir (not admin), show their location
      final lokasiInfo = _isAdminOrSuperadmin()
          ? (_includeLokasi
                ? (_selectedLokasi?.trim().isNotEmpty == true
                      ? _locationNameById(_selectedLokasi)
                      : 'Semua Lokasi')
                : currentUserLocation)
          : 'Tidak difilter';

      // ✅ Get unique payment methods from data
      final uniqueMethods = paymentBreakdown.keys.toList()..sort();

      // ✅ Create a map of payment method to transactions
      final methodTransactions = <String, List<Transaction>>{};
      for (final method in uniqueMethods) {
        methodTransactions[method] = data
            .where((t) => _normalizePaymentMethod(t.paymentMethod) == method)
            .toList();
      }

      // ✅ Filter TUNAI and NON TUNAI transactions
      final tunaiData = data
          .where((t) => _normalizePaymentMethod(t.paymentMethod) == 'TUNAI')
          .toList();
      final nonTunaiData = data
          .where((t) => _normalizePaymentMethod(t.paymentMethod) != 'TUNAI')
          .toList();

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
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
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
                    'Periode (WIB): ${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(startWib)} - ${DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(endWib)}',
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
                        _formatCurrency(totalRevenue),
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Total Add-ons',
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                      pw.Text(
                        _formatCurrency(totalAddOns),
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
            pw.SizedBox(height: 10),
            if (paymentBreakdown.isNotEmpty) ...[
              pw.Text(
                'BREAKDOWN METODE PEMBAYARAN',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Table(
                border: pw.TableBorder.all(width: 0.5),
                columnWidths: {
                  0: const pw.FlexColumnWidth(3),
                  1: const pw.FlexColumnWidth(1),
                  2: const pw.FlexColumnWidth(2),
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
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          'Jumlah',
                          style: pw.TextStyle(
                            fontSize: 8.5,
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
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                          textAlign: pw.TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                  ...paymentBreakdown.entries.map(
                    (e) => pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            e.key,
                            style: const pw.TextStyle(fontSize: 8.5),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            '${e.value['count'] ?? 0}',
                            style: const pw.TextStyle(fontSize: 8.5),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            _formatCurrency(e.value['amount'] ?? 0),
                            style: const pw.TextStyle(fontSize: 8.5),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
            ],
            // ✅ RINGKASAN PEMBAYARAN - Show actual amounts from paymentBreakdown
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
                    'RINGKASAN PEMBAYARAN',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  ...paymentBreakdown.entries.map(
                    (e) => pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '${e.key}:',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          pw.Text(
                            '${e.value['count']} transaksi | ${_formatCurrency(e.value['amount'] ?? 0)}',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 10),

            // ✅ DETAIL TRANSAKSI - Grouped by Event + Kasir (each table = 1 cashier only)
            pw.Text(
              'DETAIL TRANSAKSI',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),

            // Group transactions by Event, then by Kasir (each table = 1 cashier)
            ...(() {
              // First, group by Event
              final Map<String, List<Transaction>> eventGroups = {};
              final Map<String, String> eventLocations = {};

              for (final t in data) {
                final event = t.eventName ?? '-';
                final location = _resolveLocationName(t);

                eventGroups.putIfAbsent(event, () => []).add(t);
                if (location != '-' && !eventLocations.containsKey(event)) {
                  eventLocations[event] = location;
                }
              }

              final sortedEvents = eventGroups.keys.toList()..sort();
              final widgets = <pw.Widget>[];

              for (final event in sortedEvents) {
                final eventData = eventGroups[event]!;
                final location = eventLocations[event] ?? '-';

                // Then group by Kasir within this event
                final Map<String, List<Transaction>> cashierGroups = {};
                for (final t in eventData) {
                  final cashier = t.cashierName ?? '-';
                  cashierGroups.putIfAbsent(cashier, () => []).add(t);
                }

                final sortedCashiers = cashierGroups.keys.toList()..sort();

                for (final cashier in sortedCashiers) {
                  final cashierData = cashierGroups[cashier]!;

                  // Filter TUNAI and NON TUNAI for this cashier
                  final cashierTunai = cashierData
                      .where(
                        (t) =>
                            _normalizePaymentMethod(t.paymentMethod) == 'TUNAI',
                      )
                      .toList();
                  final cashierNonTunai = cashierData
                      .where(
                        (t) =>
                            _normalizePaymentMethod(t.paymentMethod) != 'TUNAI',
                      )
                      .toList();

                  // Header: Event | Lokasi | Kasir
                  widgets.add(
                    pw.Container(
                      margin: const pw.EdgeInsets.only(top: 10),
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey200,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Row(
                        children: [
                          pw.Text(
                            'Event: ',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey800,
                            ),
                          ),
                          pw.Text(
                            event,
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey800,
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Text(
                            'Lokasi: ',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey800,
                            ),
                          ),
                          pw.Text(
                            location,
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey800,
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Text(
                            'Kasir: ',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey800,
                            ),
                          ),
                          pw.Text(
                            cashier,
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );

                  // TUNAI table for this cashier
                  if (cashierTunai.isNotEmpty) {
                    widgets.add(
                      _buildPaymentTable(
                        title: 'TUNAI',
                        rows: cashierTunai,
                        startIndex: 0,
                        fixedLocation: location,
                      ),
                    );
                  } else {
                    widgets.add(
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 6),
                        child: pw.Text(
                          'Tidak ada data TUNAI',
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                      ),
                    );
                  }

                  // NON TUNAI table for this cashier
                  if (cashierNonTunai.isNotEmpty) {
                    widgets.add(
                      _buildPaymentTable(
                        title: 'NON TUNAI',
                        rows: cashierNonTunai,
                        startIndex: cashierTunai.length,
                        fixedLocation: location,
                      ),
                    );
                  } else {
                    widgets.add(
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 6),
                        child: pw.Text(
                          'Tidak ada data NON TUNAI',
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                      ),
                    );
                  }
                }
              }

              return widgets;
            })(),
          ],
        ),
      );

      final bytes = await pdf.save();
      if (bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('❌ Gagal membuat PDF: data kosong')),
          );
        }
        return;
      }

      final baseName =
          'laporan_shift_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

      await FileSaver.instance.saveFile(
        name: baseName,
        bytes: Uint8List.fromList(bytes),
        ext: 'pdf',
        mimeType: MimeType.pdf,
      );
    } catch (e, stack) {
      // Log detailed error for debugging
      developer.log('PDF Export Error: $e', name: 'LaporanPerShift');
      developer.log('Stack: $stack', name: 'LaporanPerShift');

      // Handle TooManyPagesException specifically
      if (e.toString().contains('TooManyPagesException')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                '❌ Terlalu banyak data untuk PDF. Coba periode yang lebih pendek atau pilih format Excel.',
              ),
            ),
          );
        }
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Gagal membuat PDF: $e')));
      }
      rethrow;
    }
  }

  // =========================
  // EXPORT EXCEL (.xlsx)
  // =========================
  Future<void> _exportExcel({
    required List<Transaction> data,
    required int totalTransactions,
    required int totalRevenue,
    required int totalAddOns,
    required String currentCashierName,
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
                  : currentCashierName)
            : 'Tidak difilter',
      ),
    ]);

    sheet.appendRow([
      ex.TextCellValue('Lokasi'),
      ex.TextCellValue(
        _isAdminOrSuperadmin()
            ? (_includeLokasi
                  ? (_selectedLokasi?.trim().isNotEmpty == true
                        ? _locationNameById(_selectedLokasi)
                        : 'Semua Lokasi')
                  : 'Tidak difilter')
            : _getCurrentUserLocationName(),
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
    sheet.appendRow([
      ex.TextCellValue('Total Add-ons'),
      ex.IntCellValue(totalAddOns),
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
      ex.TextCellValue('Event'),
      ex.TextCellValue('Tiket Utama'),
      ex.TextCellValue('Jml'),
      ex.TextCellValue('Tiket Pendamping'),
      ex.TextCellValue('Jml'),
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

      // Skip rows with null transactionDate
      if (t.transactionDate == null) continue;

      // Extract ticket information
      final mainTicket = _extractMainTicket(t);
      final companionTickets = _extractCompanionTickets(t);

      final mainTicketName = _ticketName(mainTicket);
      final mainTicketQty = _ticketQty(mainTicket);

      final companionTicketStr = companionTickets.isEmpty
          ? '-'
          : companionTickets.map((t) => _ticketName(t)).join(', ');

      final companionTicketQty = companionTickets.fold<int>(
        0,
        (sum, t) => sum + _ticketQty(t),
      );

      final row = <ex.CellValue>[
        ex.IntCellValue(i),
        ex.TextCellValue(
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(_toWib(t.transactionDate)),
        ),
        ex.TextCellValue((t.eventName ?? '-').toString()),
        ex.TextCellValue(mainTicketName == '-' ? '-' : mainTicketName),
        ex.IntCellValue(mainTicketQty),
        ex.TextCellValue(companionTicketStr),
        ex.IntCellValue(companionTicketQty),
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
  // UI BUILD - Card Design (Enhanced UI/UX)
  // =========================

  // Card widget builder - matches laporan_penjualan design
  Widget _buildCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.90),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              fontSize: 12.2,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  // Toggle row widget - matches laporan_penjualan design
  Widget _buildToggleRow({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  // Input decoration - blue theme like laporan_penjualan
  InputDecoration _inputDecoration({
    String? label,
    String? hint,
    IconData? prefixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.grey.shade50,
      isDense: true,
      prefixIcon: prefixIcon == null
          ? null
          : Icon(prefixIcon, size: 18, color: Colors.grey.shade700),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.blue.shade700, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  // =========================
  // MAIN BUILD
  // =========================
  @override
  Widget build(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);

    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;
    final bool isTablet = device == DeviceSize.tablet;
    final bool isDesktop = device == DeviceSize.desktop;

    final double hPad = isDesktop ? 40 : (isTablet ? 28 : 16);
    final double vPad = isMobile ? 16 : 24;

    // Build filter card content
    Widget filterCardContent() {
      return Column(
        children: [
          _buildToggleRow(
            title: 'Filter Kasir / Staff',
            value: _includeKasir,
            onChanged: (v) {
              setState(() {
                _includeKasir = v;
                if (!v) _selectedKasir = null;
              });
            },
          ),
          if (_includeKasir) ...[
            const SizedBox(height: 10),
            _buildKasirDropdown(),
          ],
          const SizedBox(height: 14),
          _buildToggleRow(
            title: 'Filter Lokasi',
            value: _includeLokasi,
            onChanged: (v) {
              setState(() {
                _includeLokasi = v;
                if (!v) _selectedLokasi = null;
              });
            },
          ),
          if (_includeLokasi) ...[
            const SizedBox(height: 10),
            _buildLokasiDropdown(),
          ],
        ],
      );
    }

    // Build format and date card content
    Widget formatDateCardContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Format dropdown
          Text(
            'Format Laporan',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            value: _selectedFormat,
            items: const [
              DropdownMenuItem(value: 'PDF', child: Text('PDF')),
              DropdownMenuItem(value: 'EXCEL', child: Text('Excel (.xlsx)')),
            ],
            onChanged: (v) => setState(() => _selectedFormat = v ?? 'PDF'),
            decoration: _inputDecoration(
              label: 'Format',
              hint: 'Pilih format',
              prefixIcon: Icons.description_rounded,
            ),
          ),
          const SizedBox(height: 20),

          // Date/Time pickers
          Text(
            'Periode Shift (WIB)',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),

          if (isDesktop)
            Row(
              children: [
                Expanded(
                  child: _buildDateTimePickerField(
                    label: 'Mulai',
                    isStart: true,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildDateTimePickerField(
                    label: 'Selesai',
                    isStart: false,
                  ),
                ),
              ],
            )
          else ...[
            _buildDateTimePickerField(label: 'Mulai', isStart: true),
            const SizedBox(height: 16),
            _buildDateTimePickerField(label: 'Selesai', isStart: false),
          ],

          if (_startDate != null && _endDate != null && !_isShiftValid())
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _getPeriodValidationMessage().isNotEmpty
                    ? _getPeriodValidationMessage()
                    : 'Waktu selesai harus >= waktu mulai.',
                style: GoogleFonts.poppins(
                  color: Colors.red.shade700,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      );
    }

    // Main content
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ===== HEADER CARD =====
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 16 : 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.blue.shade50.withOpacity(0.7), Colors.white],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade700,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.schedule_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Laporan Penjualan Per Shift',
                      style: GoogleFonts.poppins(
                        fontSize: isDesktop ? 28 : (isTablet ? 26 : 22),
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Generate laporan transaksi berdasarkan periode shift.',
                      style: GoogleFonts.poppins(
                        fontSize: isMobileSmall ? 11.5 : 13,
                        color: Colors.grey.shade600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // ===== FILTER CARD =====
        // Only show filter card for admin and superadmin
        if (_isAdminOrSuperadmin()) ...[
          _buildCard(
            title: 'Filter Data',
            subtitle:
                'Toggle menentukan kolom di file + filter (jika dipilih).',
            icon: Icons.filter_alt_rounded,
            accent: Colors.blue,
            child: filterCardContent(),
          ),
          const SizedBox(height: 18),
        ],

        // ===== FORMAT & DATE CARD =====
        _buildCard(
          title: 'Format & Periode',
          subtitle: 'Pilih format file dan periode waktu shift.',
          icon: Icons.calendar_month_rounded,
          accent: Colors.blue,
          child: formatDateCardContent(),
        ),

        const SizedBox(height: 18),

        // ===== DOWNLOAD CARD =====
        Container(
          padding: EdgeInsets.all(isMobile ? 14 : 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Download laporan',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w800,
                        fontSize: isMobileSmall ? 12.5 : 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isShiftValid()
                          ? 'Siap download laporan'
                          : 'Pilih periode shift agar tombol aktif.',
                      style: GoogleFonts.poppins(
                        fontSize: isMobileSmall ? 11 : 12,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                icon: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.download_rounded),
                label: Text(
                  _isLoading ? 'Memuat...' : 'Download',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w800),
                ),
                onPressed: (_isLoading || !_isShiftValid())
                    ? null
                    : _generateReport,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  disabledForegroundColor: Colors.grey.shade600,
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobileSmall ? 14 : 18,
                    vertical: isMobileSmall ? 12 : 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.blue.shade50.withOpacity(0.35), Colors.white],
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isDesktop ? 1180 : 980),
            child: content,
          ),
        ),
      ),
    );
  }

  // ===== HELPER WIDGETS FOR ENHANCED UI =====

  Widget _buildKasirDropdown() {
    if (_users.isEmpty) {
      return Text(
        'Data kasir belum tersedia',
        style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 12),
      );
    }

    final items = _users
        .map(
          (user) => DropdownMenuItem<String>(
            value: user.name.toString(),
            child: Text(
              user.name.toString(),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        )
        .toList();

    return DropdownButtonFormField<String>(
      isExpanded: true,
      value: _selectedKasir,
      hint: const Text('Pilih kasir (opsional)'),
      items: items,
      onChanged: (v) => setState(() => _selectedKasir = v),
      decoration: _inputDecoration(
        label: 'Kasir / Staff',
        hint: 'Kosong = semua staff',
        prefixIcon: Icons.person_rounded,
      ),
    );
  }

  Widget _buildLokasiDropdown() {
    if (_locations.isEmpty) {
      return Text(
        'Data lokasi belum tersedia',
        style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 12),
      );
    }

    final items = _locations
        .map(
          (loc) => DropdownMenuItem<String>(
            value: loc.id.toString(),
            child: Text(
              loc.name.toString(),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        )
        .toList();

    return DropdownButtonFormField<String>(
      isExpanded: true,
      value: _selectedLokasi,
      hint: const Text('Pilih lokasi (opsional)'),
      items: items,
      onChanged: (v) => setState(() => _selectedLokasi = v),
      decoration: _inputDecoration(
        label: 'Lokasi',
        hint: 'Kosong = semua lokasi',
        prefixIcon: Icons.location_on_rounded,
      ),
    );
  }

  Widget _buildDateTimePickerField({
    required String label,
    required bool isStart,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 12),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () => _pickDateTime(isStart: isStart),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(14),
              color: Colors.grey.shade50,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 18,
                  color: Colors.grey.shade700,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _fmtWibFromPicker(isStart ? _startDate : _endDate),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: GoogleFonts.poppins(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickDateTime({required bool isStart}) async {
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
}
