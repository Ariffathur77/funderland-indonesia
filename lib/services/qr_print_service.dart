import 'dart:typed_data';

import 'package:barcode/barcode.dart';
import 'package:funderland_indonesia/models/print_queue_item.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class QrPrintService {
  Future<List<Printer>> listPrinters() async {
    return Printing.listPrinters();
  }

  Future<Uint8List> buildBookingPdf(PrintQueueItem booking) async {
    final doc = pw.Document();
    final qr = Barcode.qrCode();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        build: (ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  booking.eventName ?? 'Funderland',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                'Order: ${booking.orderId}',
                style: const pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                'Tanggal: ${booking.bookingDate}',
                style: const pw.TextStyle(fontSize: 10),
              ),
              if ((booking.customerPhone ?? '').isNotEmpty)
                pw.Text(
                  'HP: ${booking.customerPhone}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              pw.Divider(),

              ...booking.tickets.map((t) {
                return pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      t.ticketType,
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Container(
                      width: 180,
                      height: 180,
                      child: pw.BarcodeWidget(barcode: qr, data: t.qrCode),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(t.qrCode, style: const pw.TextStyle(fontSize: 8)),
                    pw.Divider(),
                  ],
                );
              }).toList(),

              pw.Center(
                child: pw.Text(
                  'Terima kasih',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  Future<void> directPrint({
    required Printer printer,
    required Uint8List pdfBytes,
  }) async {
    await Printing.directPrintPdf(
      printer: printer,
      onLayout: (_) async => pdfBytes,
    );
  }
}
