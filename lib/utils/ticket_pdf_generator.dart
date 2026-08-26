import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/material.dart' show Color;

typedef _QrItem = ({pw.MemoryImage image, String label, String status});

class TicketPdfGenerator {
  static const int _perPage = 4; // 2×2 grid

  static Future<Uint8List> generate({
    required String orderId,
    required String eventName,
    required String customerName,
    required String transactionDate,
    required List<({String qrData, String label, String status})> qrItems,
  }) async {
    final pdf = pw.Document();
    final formattedDate = _formatDate(transactionDate);

    // Render semua QR terlebih dahulu
    final rendered = <_QrItem>[];
    for (final item in qrItems) {
      final cleanQr = item.qrData.replaceAll(RegExp(r'[()]'), '').trim();
      final bytes = await _qrToBytes(cleanQr);
      if (bytes != null) {
        rendered.add((
          image: pw.MemoryImage(bytes),
          label: item.label,
          status: item.status,
        ));
      }
    }

    if (rendered.isEmpty) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (_) => pw.Center(
            child: pw.Text(
              'Tidak ada QR code tersedia',
              style: const pw.TextStyle(fontSize: 14, color: PdfColors.grey600),
            ),
          ),
        ),
      );
      return pdf.save();
    }

    // Pisah ke chunk @_perPage
    final chunks = <List<_QrItem>>[];
    for (int i = 0; i < rendered.length; i += _perPage) {
      chunks.add(
        rendered.sublist(
          i,
          (i + _perPage) > rendered.length ? rendered.length : i + _perPage,
        ),
      );
    }

    for (final chunk in chunks) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          build: (pw.Context ctx) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // ── Header ringkas ──
                _buildHeader(orderId, eventName, customerName, formattedDate),
                pw.SizedBox(height: 16),

                // ── Grid QR ──
                pw.Expanded(
                  child: pw.GridView(
                    crossAxisCount: 2,
                    childAspectRatio: 1.0,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    children: chunk.map((item) => _qrCard(item)).toList(),
                  ),
                ),

                pw.SizedBox(height: 8),
                pw.Center(
                  child: pw.Text(
                    'Scan QR code ini di pintu masuk event • Funderland Indonesia',
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey500,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  static pw.Widget _buildHeader(
    String orderId,
    String eventName,
    String customerName,
    String date,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.8),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Funderland Indonesia',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                _headerRow('Order ID', orderId),
                _headerRow('Event', eventName),
              ],
            ),
          ),
          pw.SizedBox(width: 16),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(height: 18), // align dengan kolom kiri
                _headerRow('Customer', customerName),
                _headerRow('Tanggal', date),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _headerRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$label: ',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey700,
              ),
            ),
            pw.TextSpan(
              text: value.isNotEmpty ? value : '-',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _qrCard(_QrItem item) {
    final isUsed = item.status.toLowerCase().trim() == 'used';

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(
          color: isUsed ? PdfColors.green300 : PdfColors.grey300,
          width: 0.8,
        ),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          // Label
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: pw.BoxDecoration(
              color: _labelBgColor(item.label),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              item.label,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _labelTextColor(item.label),
              ),
            ),
          ),
          pw.SizedBox(height: 6),

          // QR image — isi penuh area
          pw.Expanded(child: pw.Center(child: pw.Image(item.image))),

          pw.SizedBox(height: 4),

          // Status
          pw.Text(
            isUsed ? '✓ Sudah di-scan' : 'Belum di-scan',
            style: pw.TextStyle(
              fontSize: 8,
              color: isUsed ? PdfColors.green700 : PdfColors.grey500,
              fontWeight: isUsed ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  static PdfColor _labelBgColor(String label) {
    final l = label.toLowerCase();
    if (l.contains('pendamping')) return PdfColors.orange50;
    if (l.contains('add-on') || l.contains('addon')) return PdfColors.blue50;
    return PdfColors.purple50;
  }

  static PdfColor _labelTextColor(String label) {
    final l = label.toLowerCase();
    if (l.contains('pendamping')) return PdfColors.orange900;
    if (l.contains('add-on') || l.contains('addon')) return PdfColors.blue900;
    return PdfColors.purple900;
  }

  static String _formatDate(String isoString) {
    try {
      final dt = DateTime.parse(isoString).toLocal();
      return DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(dt);
    } catch (_) {
      return isoString;
    }
  }

  static Future<Uint8List?> _qrToBytes(String data) async {
    final clean = data.trim();
    if (clean.isEmpty) return null;
    try {
      final painter = QrPainter(
        data: clean,
        version: QrVersions.auto,
        gapless: false,
        color: const Color(0xFF000000),
        emptyColor: const Color(0xFFFFFFFF),
      );
      final imageData = await painter.toImageData(400.0);
      return imageData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('QR render error for "$data": $e');
      return null;
    }
  }
}
