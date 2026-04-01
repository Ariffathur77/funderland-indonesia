// lib/services/laporan_pdf_service.dart
// Service untuk generate PDF laporan penjualan

import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:funderland_indonesia/models/laporan_penjualan_model.dart';

/// Generate PDF lengkap di background thread (Isolate)
@pragma('vm:entry-point')
Future<Uint8List> generateLaporanPdfInIsolate(LaporanPdfParams params) async {
  try {
    final pdf = pw.Document(compress: true);

    final currency = NumberFormat.currency(
      locale: params.currencyLocale,
      symbol: params.currencySymbol,
      decimalDigits: 0,
    );

    final dateFormat = DateFormat('dd/MM/yyyy', 'id_ID');
    final timeFormat = DateFormat('HH:mm:ss', 'id_ID');

    // ========================
    // Helper: Breakdown table
    // ========================
    pw.Widget breakdownTable(
      String title,
      Map<String, Map<String, int>> map, {
      bool isPayment = false,
    }) {
      if (map.isEmpty) return pw.SizedBox();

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

      return pw.Table(
        border: pw.TableBorder.all(width: 0.5),
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          1: const pw.FlexColumnWidth(1.5),
          2: const pw.FlexColumnWidth(2),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  'Jumlah',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  'Total',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.right,
                ),
              ),
            ],
          ),
          ...entries
              .map((e) {
                final count = e.value['count'] ?? 0;
                final amount = e.value['amount'] ?? 0;
                // Skip zero entries for cleaner report
                if (count == 0 && amount == 0) return null;
                return pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        e.key,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        '$count',
                        style: const pw.TextStyle(fontSize: 8),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        currency.format(amount),
                        style: const pw.TextStyle(fontSize: 8),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                  ],
                );
              })
              .whereType<pw.TableRow>()
              .toList(),
        ],
      );
    }

    // ========================
    // Helper: Add-ons table
    // ========================
    pw.Widget addonsTable(Map<String, Map<String, int>> map) {
      if (map.isEmpty) return pw.SizedBox();

      final entries = map.entries.toList()
        ..sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );

      return pw.Table(
        border: pw.TableBorder.all(width: 0.5),
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          1: const pw.FlexColumnWidth(1.5),
          2: const pw.FlexColumnWidth(2),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  'Add-on',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  'Qty',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  'Total',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.right,
                ),
              ),
            ],
          ),
          ...entries
              .map((e) {
                final qty = e.value['qty'] ?? 0;
                final amount = e.value['amount'] ?? 0;
                if (qty == 0 && amount == 0) return null;
                return pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        e.key,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        '$qty',
                        style: const pw.TextStyle(fontSize: 8),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        currency.format(amount),
                        style: const pw.TextStyle(fontSize: 8),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                  ],
                );
              })
              .whereType<pw.TableRow>()
              .toList(),
        ],
      );
    }

    // ========================
    // STEP 1: Filter transaksi
    // ========================
    final filteredTxs = params.rawTransactions.where((tx) {
      bool include = true;

      if (params.filterByDate) {
        final txDateStr = tx['transactionDate'] as String?;
        if (txDateStr != null) {
          final txDate = DateTime.parse(txDateStr).toLocal();
          final startDate = DateTime.parse(params.startDateIso).toLocal();
          final endDate = DateTime.parse(params.endDateIso).toLocal();
          include = !txDate.isBefore(startDate) && !txDate.isAfter(endDate);
        }
      }

      if (!include) return false;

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

        if (!txCashier.contains(params.cashierFilter.toLowerCase()))
          return false;
      }

      if (params.filterByLocation && params.locationFilter.isNotEmpty) {
        final txLocation = (tx['lokasiName'] as String? ?? '').toLowerCase();
        if (!txLocation.contains(params.locationFilter.toLowerCase()))
          return false;
      }

      if (params.isKasirLogin) {
        if (params.kasirName.isNotEmpty) {
          final txCashier = (tx['cashierDisplay'] as String? ?? '')
              .toLowerCase();
          if (!txCashier.contains(params.kasirName.toLowerCase())) return false;
        }
        if (params.locationName.isNotEmpty) {
          final txLocation = (tx['lokasiName'] as String? ?? '').toLowerCase();
          if (!txLocation.contains(params.locationName.toLowerCase()))
            return false;
        }
      }

      return true;
    }).toList();

    // ========================
    // STEP 2: Pisahkan berdasarkan paymentMethod
    // ========================
    final tunaiRows = <Map<String, dynamic>>[];
    final nonTunaiRows = <Map<String, dynamic>>[];
    final midtransRows = <Map<String, dynamic>>[];

    // ✅ Use same payment bucket logic as laporan_penjualan_content.dart
    // Keys: 'CASH', 'NON-TUNAI', 'MIDTRANS'
    String getPaymentGroup(Map<String, dynamic> tx) {
      final paymentMethod = (tx['paymentMethod'] as String? ?? '')
          .toLowerCase();
      final paymentStatus = (tx['paymentStatus'] as String? ?? '')
          .toLowerCase();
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
      final txDate =
          DateTime.tryParse(tx['transactionDate'] ?? '')?.toLocal() ??
          DateTime.now();

      // Get qty from items array (like Excel does)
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

      // Fallback to utama_qty/companion_qty if items array is empty
      // Also check ticket_quantity and companion_quantity (from /reports/transactions)
      if (utamaQty == 0 && pendampingQty == 0) {
        utamaQty =
            int.tryParse('${tx['utama_qty'] ?? tx['ticket_quantity'] ?? 0}') ??
            0;
        pendampingQty =
            int.tryParse(
              '${tx['companion_qty'] ?? tx['companion_quantity'] ?? 0}',
            ) ??
            0;
      }

      final row = {
        'tgl': dateFormat.format(txDate),
        'jam': timeFormat.format(txDate),
        'eventName': tx['event_name'] ?? '-', // sesuaikan key API
        'customerName': tx['customerName'] ?? '-',
        'locationName': tx['lokasiName'] ?? '-',
        'utamaQty': utamaQty,
        'pendampingQty': pendampingQty,
        'scanQty': int.tryParse('${tx['scan'] ?? 0}') ?? 0,
        'total': int.tryParse('${tx['total'] ?? 0}') ?? 0,
        // Print status: samakan dengan Excel - jika scan >= 1 maka "Ya", selain itu "Tidak"
        'printed': (int.tryParse('${tx['scan'] ?? 0}') ?? 0) >= 1,
      };

      if (group == 'CASH') {
        tunaiRows.add(row);
      } else if (group == 'MIDTRANS') {
        midtransRows.add(row);
      } else {
        nonTunaiRows.add(row);
      }
    }

    // ========================
    // STEP 3: Hitung total sekali saja
    // ========================
    int sumQty(List<Map<String, dynamic>> rows, String key) {
      return rows.fold(0, (sum, r) => sum + (r[key] as int? ?? 0));
    }

    Map<String, int> totals(List<Map<String, dynamic>> rows) {
      return {
        'utama': sumQty(rows, 'utamaQty'),
        'pendamping': sumQty(rows, 'pendampingQty'),
        'total': sumQty(rows, 'total'),
      };
    }

    final totalTunai = totals(tunaiRows);
    final totalNonTunai = totals(nonTunaiRows);
    final totalMidtrans = totals(midtransRows);

    // ========================
    // STEP 4: Header PDF + Breakdown Sections
    // ========================
    pw.Widget buildHeader() {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(
            child: pw.Text(
              'LAPORAN DETAIL PENJUALAN',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Container(
            padding: const pw.EdgeInsets.all(4),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(2),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Kasir: ${params.cashierName.isEmpty ? '-' : params.cashierName}',
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Event: ${params.eventText}',
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Periode: ${params.periodeText}',
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Export: ${params.exportDate}',
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ✅ RINGKASAN Section
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(4),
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
                pw.SizedBox(height: 4),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Transaksi',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      '${params.totalTransactions}',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Add-ons',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      currency.format(params.totalAddonsRevenue),
                      style: pw.TextStyle(
                        fontSize: 8,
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
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      currency.format(params.totalRevenue),
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ✅ BREAKDOWN Sections
          pw.SizedBox(height: 8),

          // Payment Breakdown
          if (params.paymentBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN METODE PEMBAYARAN',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            breakdownTable('Metode', params.paymentBreakdown, isPayment: true),
            pw.SizedBox(height: 8),
          ],

          // Status Breakdown
          if (params.statusBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN STATUS PEMBAYARAN',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            breakdownTable('Status', params.statusBreakdown),
            pw.SizedBox(height: 8),
          ],

          // Add-ons Breakdown
          if (params.addonsBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN ADD-ONS',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            addonsTable(params.addonsBreakdown),
            pw.SizedBox(height: 8),
          ],

          // Cashier Breakdown
          if (params.cashierBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN KASIR',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            breakdownTable('Kasir', params.cashierBreakdown),
            pw.SizedBox(height: 8),
          ],

          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 4),
        ],
      );
    }

    // ========================
    // STEP 5: Build table section
    // ========================
    final content = <pw.Widget>[buildHeader(), pw.SizedBox(height: 8)];

    void addTableSection(
      List<Map<String, dynamic>> rows,
      String title,
      Map<String, int> totalMap,
    ) {
      if (rows.isEmpty) return;

      content.add(
        pw.Text(
          title,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
      );
      content.add(pw.SizedBox(height: 4));

      final data = rows.asMap().entries.map((entry) {
        final idx = entry.key;
        final r = entry.value;
        // Date and time stacked in same cell (date on top, time below)
        return [
          (idx + 1).toString(),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(r['tgl'] ?? '', style: const pw.TextStyle(fontSize: 6.5)),
              pw.Text(r['jam'] ?? '', style: const pw.TextStyle(fontSize: 6)),
            ],
          ),
          r['eventName'] ?? '',
          r['customerName'] ?? '',
          r['locationName'] ?? '',
          (r['utamaQty'] ?? 0).toString(),
          (r['pendampingQty'] ?? 0).toString(),
          currency.format(r['total'] ?? 0),
          (r['scanQty'] ?? 0).toString(),
          r['printed'] == true ? 'Ya' : 'Tidak',
        ];
      }).toList();

      // Tambah row total
      data.add([
        '',
        'TOTAL',
        '',
        '',
        '',
        totalMap['utama'].toString(),
        totalMap['pendamping'].toString(),
        currency.format(totalMap['total']),
        '',
        '',
      ]);

      content.add(
        pw.TableHelper.fromTextArray(
          headers: [
            'No',
            'Tanggal',
            'Event',
            'Customer',
            'Lokasi',
            'Utama',
            'Pendamping',
            'Total',
            'Scan',
            'Print',
          ],
          data: data,
          headerStyle: pw.TextStyle(
            fontSize: 7,
            fontWeight: pw.FontWeight.bold,
          ),
          cellStyle: const pw.TextStyle(fontSize: 6.5),
          border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey400),
          cellPadding: const pw.EdgeInsets.all(1),
          cellAlignment: pw.Alignment.center,
          headerAlignment: pw.Alignment.center,
          cellAlignments: {7: pw.Alignment.centerLeft},
          columnWidths: {
            0: const pw.FixedColumnWidth(25),
            1: const pw.FixedColumnWidth(45),
            2: const pw.FlexColumnWidth(1.2),
            3: const pw.FlexColumnWidth(1.0),
            4: const pw.FlexColumnWidth(0.8),
            5: const pw.FixedColumnWidth(40),
            6: const pw.FixedColumnWidth(45),
            7: const pw.FixedColumnWidth(55),
            8: const pw.FixedColumnWidth(25),
            9: const pw.FixedColumnWidth(30),
          },
        ),
      );
      content.add(pw.SizedBox(height: 8));
    }

    addTableSection(tunaiRows, 'CASH', totalTunai);
    addTableSection(nonTunaiRows, 'NON-TUNAI', totalNonTunai);
    addTableSection(midtransRows, 'MIDTRANS', totalMidtrans);

    // ========================
    // STEP 6: Build document
    // ========================
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginLeft: 15,
          marginRight: 15,
          marginTop: 15,
          marginBottom: 15,
        ),
        build: (context) => content,
      ),
    );

    return Uint8List.fromList(await pdf.save());
  } catch (e) {
    rethrow;
  }
}

/// Generate PDF method lama di isolate
@pragma('vm:entry-point')
Future<Uint8List> generatePdfInIsolate(PdfGenerateParams params) async {
  final pdf = pw.Document(compress: true);
  final currency = NumberFormat.currency(
    locale: params.currencyLocale,
    symbol: params.currencySymbol,
    decimalDigits: 0,
  );

  pw.Widget buildHeader() {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Center(
          child: pw.Text(
            'LAPORAN DETAIL PENJUALAN',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Container(
          padding: const pw.EdgeInsets.all(2),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400),
            borderRadius: pw.BorderRadius.circular(2),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Kasir: ${params.cashierName.isEmpty ? '-' : params.cashierName}',
                      style: const pw.TextStyle(fontSize: 6),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      'Event: ${params.eventText}',
                      style: const pw.TextStyle(fontSize: 6),
                    ),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Periode: ${params.periodeText}',
                      style: const pw.TextStyle(fontSize: 6),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      'Export: ${params.exportDate}',
                      style: const pw.TextStyle(fontSize: 6),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget tableFor(String title, List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            '-Tidak ada data-',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.SizedBox(height: 8),
        ],
      );
    }

    final displayRows = rows;

    int totalUtama = 0;
    int totalPendamping = 0;
    int totalAmt = 0;

    final data = displayRows.asMap().entries.map((entry) {
      final idx = entry.key;
      final r = entry.value;
      totalUtama += (r['utamaQty'] as int?) ?? 0;
      totalPendamping += (r['pendampingQty'] as int?) ?? 0;
      totalAmt += (r['total'] as int?) ?? 0;
      // Date and time stacked in same cell (date on top, time below)
      return [
        (idx + 1).toString(),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(r['tgl'] ?? '', style: const pw.TextStyle(fontSize: 6.5)),
            pw.Text(r['jam'] ?? '', style: const pw.TextStyle(fontSize: 6)),
          ],
        ),
        r['eventName'] ?? '',
        (r['utamaQty'] ?? 0).toString(),
        (r['pendampingQty'] ?? 0).toString(),
        currency.format(r['total'] ?? 0),
        (r['scanQty'] ?? 0).toString(),
        r['printed'] == true ? 'Ya' : 'Tidak',
      ];
    }).toList();

    data.add([
      '',
      '',
      'TOTAL',
      totalUtama.toString(),
      totalPendamping.toString(),
      currency.format(totalAmt),
      '',
      '',
    ]);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.TableHelper.fromTextArray(
          headers: [
            'No',
            'Tanggal',
            'Event',
            'Utama',
            'Pendamping',
            'Total',
            'Scan',
            'Print',
          ],
          data: data,
          headerStyle: pw.TextStyle(
            fontSize: 7,
            fontWeight: pw.FontWeight.bold,
          ),
          cellStyle: const pw.TextStyle(fontSize: 6.5),
          border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey400),
          cellAlignment: pw.Alignment.center,
          headerAlignment: pw.Alignment.center,
          cellAlignments: {5: pw.Alignment.centerLeft},
          cellPadding: const pw.EdgeInsets.all(1),
          columnWidths: {
            0: const pw.FixedColumnWidth(30),
            1: const pw.FixedColumnWidth(45),
            2: const pw.FlexColumnWidth(1.5),
            3: const pw.FixedColumnWidth(40),
            4: const pw.FixedColumnWidth(50),
            5: const pw.FixedColumnWidth(65),
            6: const pw.FixedColumnWidth(30),
            7: const pw.FixedColumnWidth(35),
          },
        ),
        pw.SizedBox(height: 10),
      ],
    );
  }

  try {
    int tableCount = 0;
    if (params.tunaiRows.isNotEmpty) tableCount++;
    if (params.nonTunaiRows.isNotEmpty) tableCount++;
    if (params.midtransRows.isNotEmpty) tableCount++;

    if (tableCount == 0) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.copyWith(
            marginLeft: 15,
            marginRight: 15,
            marginTop: 15,
            marginBottom: 15,
          ),
          build: (context) => pw.Center(
            child: pw.Text('Tidak ada data untuk periode yang dipilih'),
          ),
        ),
      );
      return Uint8List.fromList(await pdf.save());
    }

    final content = <pw.Widget>[buildHeader(), pw.SizedBox(height: 8)];

    if (params.tunaiRows.isNotEmpty) {
      content.add(tableFor('CASH', params.tunaiRows));
    }
    if (params.nonTunaiRows.isNotEmpty) {
      content.add(tableFor('NON TUNAI', params.nonTunaiRows));
    }
    if (params.midtransRows.isNotEmpty) {
      content.add(tableFor('MIDTRANS', params.midtransRows));
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginLeft: 15,
          marginRight: 15,
          marginTop: 15,
          marginBottom: 15,
        ),
        orientation: pw.PageOrientation.portrait,
        maxPages: 1000,
        build: (context) => content,
      ),
    );
  } catch (e) {
    if (e.toString().contains('TooManyPagesException')) {
      final content = <pw.Widget>[buildHeader(), pw.SizedBox(height: 8)];

      if (params.tunaiRows.isNotEmpty) {
        content.add(tableFor('CASH', params.tunaiRows));
      }
      if (params.nonTunaiRows.isNotEmpty) {
        content.add(tableFor('NON TUNAI', params.nonTunaiRows));
      }
      if (params.midtransRows.isNotEmpty) {
        content.add(tableFor('MIDTRANS', params.midtransRows));
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.copyWith(
            marginLeft: 15,
            marginRight: 15,
            marginTop: 15,
            marginBottom: 15,
          ),
          orientation: pw.PageOrientation.portrait,
          maxPages: 1000,
          build: (context) => content,
        ),
      );
    } else {
      rethrow;
    }
  }

  return Uint8List.fromList(await pdf.save());
}
