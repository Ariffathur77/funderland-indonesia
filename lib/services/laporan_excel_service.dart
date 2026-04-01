// lib/services/laporan_excel_service.dart
// Service untuk generate Excel laporan penjualan (Full Isolate - SUPER CEPAT)

import 'dart:typed_data';

import 'package:excel/excel.dart' as ex;
import 'package:intl/intl.dart';

/// Params untuk Excel generation di isolate
class ExcelParams {
  final List<Map<String, dynamic>> rawTransactions;
  final String cashierName;
  final String periodeText;
  final String eventText;
  final String exportDate;

  // Filter parameters
  final bool filterByDate;
  final String startDateIso;
  final String endDateIso;
  final bool filterByCashier;
  final String cashierFilter;
  final bool filterByLocation;
  final String locationFilter;

  // Breakdown data
  final int totalTransactions;
  final int totalRevenue;
  final int totalAddonsRevenue;
  final Map<String, Map<String, int>> paymentBreakdown;
  final Map<String, Map<String, int>> statusBreakdown;
  final Map<String, Map<String, int>> addonsBreakdown;
  final Map<String, Map<String, int>> cashierBreakdown;

  ExcelParams({
    required this.rawTransactions,
    required this.cashierName,
    required this.periodeText,
    required this.eventText,
    required this.exportDate,
    required this.filterByDate,
    required this.startDateIso,
    required this.endDateIso,
    required this.filterByCashier,
    required this.cashierFilter,
    required this.filterByLocation,
    required this.locationFilter,
    required this.totalTransactions,
    required this.totalRevenue,
    required this.totalAddonsRevenue,
    required this.paymentBreakdown,
    required this.statusBreakdown,
    required this.addonsBreakdown,
    required this.cashierBreakdown,
  });
}

/// Generate Excel LENGKAP di isolate dengan appendRow (SUPER CEPAT)
@pragma('vm:entry-point')
Future<Uint8List> generateExcelInIsolate(ExcelParams params) async {
  final excel = ex.Excel.createExcel();
  String mainSheetName = excel.getDefaultSheet() ?? 'Sheet1';
  final sheet = excel.sheets[mainSheetName];

  if (sheet == null) {
    throw Exception('Could not create Excel sheet');
  }

  final currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // ========== FILTER DATA DI ISOLATE ==========
  final filteredTxs = <Map<String, dynamic>>[];

  for (final tx in params.rawTransactions) {
    bool include = true;

    // Filter by date
    if (params.filterByDate && params.startDateIso.isNotEmpty) {
      final txDateStr = tx['transactionDate'] as String?;
      if (txDateStr != null) {
        try {
          final txDate = DateTime.parse(txDateStr);
          final startDate = DateTime.parse(params.startDateIso);
          final endDate = DateTime.parse(params.endDateIso);
          include =
              !txDate.isBefore(startDate) &&
              txDate.isBefore(endDate.add(const Duration(minutes: 1)));
        } catch (_) {}
      }
    }

    if (!include) continue;

    // Filter by cashier
    if (params.filterByCashier && params.cashierFilter.isNotEmpty) {
      // Get payment method and status to check for Midtrans
      final paymentMethod = (tx['paymentMethod'] as String? ?? '')
          .toLowerCase();
      final paymentStatus = (tx['paymentStatus'] as String? ?? '')
          .toLowerCase();

      // Check if Midtrans transaction - use "Biantika" for these
      final isMidtrans =
          paymentMethod.contains('midtrans') ||
          paymentMethod.contains('qris') ||
          paymentStatus.contains('settlement') ||
          paymentStatus.contains('capture');

      // Get cashier name - use "Biantika" for Midtrans, otherwise use cashierDisplay
      String txCashier;
      if (isMidtrans) {
        txCashier = 'biantika';
      } else {
        txCashier = (tx['cashierDisplay'] as String? ?? '').toLowerCase();
      }

      if (!txCashier.contains(params.cashierFilter.toLowerCase())) {
        continue;
      }
    }

    // Filter by location
    if (params.filterByLocation && params.locationFilter.isNotEmpty) {
      final txLocation = (tx['lokasiName'] as String? ?? '').toLowerCase();
      if (!txLocation.contains(params.locationFilter.toLowerCase())) {
        continue;
      }
    }

    filteredTxs.add(tx);
  }

  // ========== PROSES DATA DI ISOLATE ==========
  final tunaiRows = <List<dynamic>>[];
  final nonTunaiRows = <List<dynamic>>[];
  final midtransRows = <List<dynamic>>[];

  // ✅ Use same payment bucket logic as laporan_penjualan_content.dart
  // Keys: 'CASH', 'NON-TUNAI', 'MIDTRANS'
  String getPaymentGroup(Map<String, dynamic> tx) {
    final paymentMethod = (tx['paymentMethod'] as String? ?? '').toLowerCase();
    final paymentStatus = (tx['paymentStatus'] as String? ?? '').toLowerCase();
    final cashReceived = tx['cashReceived'] as int? ?? 0;
    final isPaid = tx['isPaid'] as bool? ?? false;

    // 1) CASH - only if payment method explicitly says cash/tunai/kas/pos OR cashReceived > 0
    // IMPORTANT: Use exact match or startsWith to avoid "non-tunai" being matched as "tunai"
    final pm = paymentMethod.trim();
    if (pm == 'tunai' ||
        pm == 'cash' ||
        pm == 'kas' ||
        pm == 'pos' ||
        pm.startsWith('tunai ') ||
        pm.startsWith('tunai,') ||
        pm.startsWith('cash ') ||
        pm.startsWith('cash,') ||
        pm.startsWith('kas ') ||
        pm.startsWith('kas,') ||
        pm.startsWith('pos ') ||
        pm.startsWith('pos,') ||
        cashReceived > 0) {
      return 'CASH';
    }

    // 2) MIDTRANS by keyword
    const midtransKeywords = [
      'midtrans',
      'snap',
      'qris',
      'gopay',
      'shopeepay',
      'ovo',
      'dana',
      'linkaja',
      'paylater',
      'akulaku',
      'kredivo',
      'credit_card',
      'debit_online',
      'va',
      'virtual_account',
      'bank_transfer',
      'echannel',
      'bca_va',
      'bni_va',
      'bri_va',
      'mandiri_va',
      'permata_va',
      'indomaret',
      'alfamart',
    ];

    bool isMidtrans = false;
    for (final kw in midtransKeywords) {
      if (paymentMethod.contains(kw)) {
        isMidtrans = true;
        break;
      }
    }
    if (!isMidtrans &&
        (paymentStatus.contains('settlement') ||
            paymentStatus.contains('capture'))) {
      isMidtrans = true;
    }

    if (isMidtrans) return 'MIDTRANS';

    // 3) NON-TUNAI - if empty payment method but isPaid, treat as NON-TUNAI
    // (not CASH, because if it was cash, cashReceived would be > 0 or payment method would be set)
    if (paymentMethod.isEmpty && isPaid) {
      return 'NON-TUNAI';
    }

    // 4) Default fallback - if paymentMethod is empty and not paid, could be CASH
    // but safer to treat as NON-TUNAI for now
    return 'NON-TUNAI';
  }

  for (final tx in filteredTxs) {
    final group = getPaymentGroup(tx);
    final txDateStr = tx['transactionDate'] as String?;
    DateTime txDate = DateTime.now();
    if (txDateStr != null) {
      try {
        txDate = DateTime.parse(txDateStr);
      } catch (_) {}
    }

    // Get qty from items
    final items = tx['items'] as List<dynamic>? ?? [];
    int utamaQty = 0;
    int pendampingQty = 0;

    for (final item in items) {
      final qty = (item['quantity'] as int?) ?? 0;
      final isUtama = (item['isPrimary'] as bool?) ?? false;
      if (isUtama) {
        utamaQty += qty;
      } else {
        pendampingQty += qty;
      }
    }

    // Fallback - cek juga ticket_quantity dan companion_quantity (dari /reports/transactions)
    if (utamaQty == 0 && pendampingQty == 0) {
      utamaQty =
          (tx['utama_qty'] as int?) ?? (tx['ticket_quantity'] as int?) ?? 0;
      pendampingQty =
          (tx['companion_qty'] as int?) ??
          (tx['companion_quantity'] as int?) ??
          0;
    }

    final tgl = DateFormat('dd/MM/yyyy', 'id_ID').format(txDate);
    final jam = DateFormat('HH:mm:ss', 'id_ID').format(txDate);
    // Date and time stacked in same cell (date on top, time below)
    final dateTime = '$tgl\n$jam';
    final eventName = tx['event_name'] as String? ?? 'REGULAR';
    final customerName = tx['customerName'] as String? ?? '-';
    final locationName = tx['lokasiName'] as String? ?? '-';
    final total = tx['total'] as int? ?? 0;
    final scanQty = tx['scan'] as int? ?? 0;
    final printed = scanQty >= 1 ? 'Ya' : 'Tidak';

    final row = [
      dateTime,
      eventName,
      customerName,
      locationName,
      utamaQty,
      pendampingQty,
      currency.format(total),
      scanQty,
      printed,
    ];

    if (group == 'CASH') {
      tunaiRows.add(row);
    } else if (group == 'MIDTRANS') {
      midtransRows.add(row);
    } else {
      nonTunaiRows.add(row);
    }
  }

  // ========== GENERATE EXCEL DENGAN appendRow (SUPER CEPAT) ==========

  // Helper: Write breakdown
  void writeBreakdown(
    String title,
    Map<String, Map<String, int>> map, {
    bool isPayment = false,
  }) {
    if (map.isEmpty) return;

    final entries = map.entries.toList();

    if (isPayment) {
      const order = ['CASH', 'NON-TUNAI', 'MIDTRANS'];
      entries.sort((a, b) {
        final ia = order.indexOf(a.key);
        final ib = order.indexOf(b.key);
        if (ia == -1 && ib == -1) {
          return (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0);
        }
        if (ia == -1) return 1;
        if (ib == -1) return -1;
        return ia.compareTo(ib);
      });
    } else {
      entries.sort(
        (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
      );
    }

    sheet.appendRow([ex.TextCellValue(title)]);
    sheet.appendRow([
      ex.TextCellValue('Nama'),
      ex.TextCellValue('Jumlah'),
      ex.TextCellValue('Total'),
    ]);

    for (final e in entries) {
      final count = e.value['count'] ?? 0;
      final amount = e.value['amount'] ?? 0;
      if (count == 0 && amount == 0) continue;
      sheet.appendRow([
        ex.TextCellValue(e.key),
        ex.IntCellValue(count),
        ex.IntCellValue(amount),
      ]);
    }
    sheet.appendRow([]);
  }

  // Helper: Write add-ons breakdown
  void writeAddons(String title, Map<String, Map<String, int>> map) {
    if (map.isEmpty) return;

    final entries = map.entries.toList()
      ..sort(
        (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
      );

    sheet.appendRow([ex.TextCellValue(title)]);
    sheet.appendRow([
      ex.TextCellValue('Nama'),
      ex.TextCellValue('Qty'),
      ex.TextCellValue('Total'),
    ]);

    for (final e in entries) {
      final qty = e.value['qty'] ?? 0;
      final amount = e.value['amount'] ?? 0;
      if (qty == 0 && amount == 0) continue;
      sheet.appendRow([
        ex.TextCellValue(e.key),
        ex.IntCellValue(qty),
        ex.IntCellValue(amount),
      ]);
    }
    sheet.appendRow([]);
  }

  // ========== HEADER INFO ==========
  sheet.appendRow([ex.TextCellValue('LAPORAN DETAIL PENJUALAN')]);
  sheet.appendRow([
    ex.TextCellValue(
      'Kasir: ${params.cashierName.isEmpty ? '-' : params.cashierName}',
    ),
  ]);
  sheet.appendRow([ex.TextCellValue('Periode: ${params.periodeText}')]);
  sheet.appendRow([ex.TextCellValue('Event: ${params.eventText}')]);
  sheet.appendRow([ex.TextCellValue('Export: ${params.exportDate}')]);
  sheet.appendRow([]); // Empty row

  // ========== RINGKASAN ==========
  sheet.appendRow([ex.TextCellValue('RINGKASAN')]);
  sheet.appendRow([
    ex.TextCellValue('Total Transaksi'),
    ex.IntCellValue(params.totalTransactions),
  ]);
  sheet.appendRow([
    ex.TextCellValue('Total Add-ons'),
    ex.IntCellValue(params.totalAddonsRevenue),
  ]);
  sheet.appendRow([
    ex.TextCellValue('Total Pendapatan'),
    ex.IntCellValue(params.totalRevenue),
  ]);
  sheet.appendRow([]);

  // ========== BREAKDOWNS ==========
  writeBreakdown(
    'BREAKDOWN METODE PEMBAYARAN',
    params.paymentBreakdown,
    isPayment: true,
  );
  writeBreakdown('BREAKDOWN STATUS PEMBAYARAN', params.statusBreakdown);
  writeAddons('BREAKDOWN ADD-ONS', params.addonsBreakdown);
  writeBreakdown('BREAKDOWN KASIR', params.cashierBreakdown);

  sheet.appendRow([]); // Empty row
  sheet.appendRow([ex.TextCellValue('DETAIL TRANSAKSI')]);
  sheet.appendRow([]); // Empty row

  final headers = [
    'Tanggal',
    'Event',
    'Customer',
    'Lokasi',
    'Utama',
    'Pendamping',
    'Total',
    'Scan',
    'Print',
  ];

  // CASH
  sheet.appendRow([ex.TextCellValue('CASH')]);
  sheet.appendRow(headers.map((e) => ex.TextCellValue(e)).toList());

  int totalUtamaTunai = 0,
      totalPendampingTunai = 0,
      totalAmtTunai = 0,
      totalScanTunai = 0;
  for (final r in tunaiRows) {
    sheet.appendRow(
      r.map((e) {
        if (e is int) return ex.IntCellValue(e);
        return ex.TextCellValue(e.toString());
      }).toList(),
    );
    totalUtamaTunai += r[4] as int;
    totalPendampingTunai += r[5] as int;
    totalAmtTunai += (r[6] as String).replaceAll(RegExp(r'[^\d]'), '').isEmpty
        ? 0
        : int.tryParse((r[6] as String).replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
    totalScanTunai += r[7] as int;
  }

  sheet.appendRow([
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue('TOTAL'),
    ex.IntCellValue(totalUtamaTunai),
    ex.IntCellValue(totalPendampingTunai),
    ex.TextCellValue(currency.format(totalAmtTunai)),
    ex.IntCellValue(totalScanTunai),
  ]);
  sheet.appendRow([]); // Empty row

  // NON-TUNAI
  sheet.appendRow([ex.TextCellValue('NON-TUNAI')]);
  sheet.appendRow(headers.map((e) => ex.TextCellValue(e)).toList());

  int totalUtamaNonTunai = 0,
      totalPendampingNonTunai = 0,
      totalAmtNonTunai = 0,
      totalScanNonTunai = 0;
  for (final r in nonTunaiRows) {
    sheet.appendRow(
      r.map((e) {
        if (e is int) return ex.IntCellValue(e);
        return ex.TextCellValue(e.toString());
      }).toList(),
    );
    totalUtamaNonTunai += r[4] as int;
    totalPendampingNonTunai += r[5] as int;
    totalAmtNonTunai +=
        (r[6] as String).replaceAll(RegExp(r'[^\d]'), '').isEmpty
        ? 0
        : int.tryParse((r[6] as String).replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
    totalScanNonTunai += r[7] as int;
  }

  sheet.appendRow([
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue('TOTAL'),
    ex.IntCellValue(totalUtamaNonTunai),
    ex.IntCellValue(totalPendampingNonTunai),
    ex.TextCellValue(currency.format(totalAmtNonTunai)),
    ex.IntCellValue(totalScanNonTunai),
  ]);
  sheet.appendRow([]); // Empty row

  // MIDTRANS
  sheet.appendRow([ex.TextCellValue('MIDTRANS')]);
  sheet.appendRow(headers.map((e) => ex.TextCellValue(e)).toList());

  int totalUtamaMidtrans = 0,
      totalPendampingMidtrans = 0,
      totalAmtMidtrans = 0,
      totalScanMidtrans = 0;
  for (final r in midtransRows) {
    sheet.appendRow(
      r.map((e) {
        if (e is int) return ex.IntCellValue(e);
        return ex.TextCellValue(e.toString());
      }).toList(),
    );
    totalUtamaMidtrans += r[4] as int;
    totalPendampingMidtrans += r[5] as int;
    totalAmtMidtrans +=
        (r[6] as String).replaceAll(RegExp(r'[^\d]'), '').isEmpty
        ? 0
        : int.tryParse((r[6] as String).replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
    totalScanMidtrans += r[7] as int;
  }

  sheet.appendRow([
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue(''),
    ex.TextCellValue('TOTAL'),
    ex.IntCellValue(totalUtamaMidtrans),
    ex.IntCellValue(totalPendampingMidtrans),
    ex.TextCellValue(currency.format(totalAmtMidtrans)),
    ex.IntCellValue(totalScanMidtrans),
  ]);

  // Encode
  final bytes = excel.encode();
  if (bytes == null || bytes.isEmpty) {
    throw Exception('Failed to encode Excel file');
  }

  return Uint8List.fromList(bytes);
}
