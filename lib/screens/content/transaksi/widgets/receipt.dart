import 'package:flutter/material.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class CashReceiptDialog extends StatefulWidget {
  final String eventName;
  final DateTime purchasedAt;
  final List<String> qrList; // 1 tiket = 1 qr string

  const CashReceiptDialog({
    super.key,
    required this.eventName,
    required this.purchasedAt,
    required this.qrList,
  });

  @override
  State<CashReceiptDialog> createState() => _CashReceiptDialogState();
}

class _CashReceiptDialogState extends State<CashReceiptDialog> {
  late final PageController _pageController;
  int _index = 0;

  // Jakarta timezone
  static bool _tzInited = false;
  tz.Location _jakarta() {
    if (!_tzInited) {
      tzdata.initializeTimeZones();
      _tzInited = true;
    }
    return tz.getLocation('Asia/Jakarta');
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _jakarta();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final double maxWidth = switch (device) {
      DeviceSize.mobileSmall => 360,
      DeviceSize.mobile => 420,
      DeviceSize.tablet => 520,
      DeviceSize.desktop => 560,
    };

    final radius = (sizes.radius + 4).clamp(12, 22).toDouble();
    final total = widget.qrList.isEmpty ? 1 : widget.qrList.length;

    final purchasedText = DateFormat(
      'dd MMMM yyyy, HH:mm',
      'id_ID',
    ).format(tz.TZDateTime.from(widget.purchasedAt, _jakarta()));

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // header (UI dialog tetap)
                Text(
                  'RECEIPT TUNAI',
                  style: TextStyle(
                    fontSize: sizes.h3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),

                Text(
                  widget.eventName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: sizes.body + 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),

                Text(
                  'Tanggal pembelian: $purchasedText',
                  style: TextStyle(
                    fontSize: sizes.body - 1,
                    color: Colors.grey.shade700,
                  ),
                ),

                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 14),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.orange.withOpacity(0.25)),
                  ),
                  child: Text(
                    'Tiket ${_index + 1}/$total',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  height: 280,
                  child: widget.qrList.isEmpty
                      ? _qrCard(
                          context: context,
                          qrData: '-',
                          label: 'QR tidak tersedia',
                        )
                      : PageView.builder(
                          controller: _pageController,
                          itemCount: widget.qrList.length,
                          onPageChanged: (i) => setState(() => _index = i),
                          itemBuilder: (_, i) => _qrCard(
                            context: context,
                            qrData: widget.qrList[i],
                            label: 'Scan di gate',
                          ),
                        ),
                ),

                const SizedBox(height: 10),

                if (widget.qrList.length > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(widget.qrList.length, (i) {
                      final active = i == _index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 18 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active ? Colors.orange : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),

                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final pdf = await _generateThermal80mmPdfCentered();
                          await Printing.layoutPdf(
                            onLayout: (_) => pdf.save(),
                            name: 'Receipt_${widget.eventName}',
                          );
                        },
                        icon: const Icon(Icons.print),
                        label: const Text('Print'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(sizes.radius),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'Tutup',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _qrCard({
    required BuildContext context,
    required String qrData,
    required String label,
  }) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(data: qrData, size: 220, gapless: false),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ✅ PDF THERMAL 80mm
  // ✅ QR 5x5 cm (50mm x 50mm)
  // ✅ CENTER (horizontal + vertical)
  // ✅ HAPUS "RECEIPT TUNAI"
  // ✅ HAPUS TEXT QR CODE
  // ============================================================
  Future<pw.Document> _generateThermal80mmPdfCentered() async {
    final pdf = pw.Document();

    // thermal 80mm
    const double paperWidthMm = 80;
    const double paperHeightMm = 120; // kalau mau lebih pendek, turunin

    // QR 5x5 cm
    const double qrSizeMm = 50;

    final pageFormat = PdfPageFormat(
      paperWidthMm * PdfPageFormat.mm,
      paperHeightMm * PdfPageFormat.mm,
      marginAll: 0,
    );

    final purchased = tz.TZDateTime.from(widget.purchasedAt, _jakarta());
    final purchasedText = DateFormat(
      'dd MMM yyyy, HH:mm',
      'id_ID',
    ).format(purchased);

    final tickets = widget.qrList.isNotEmpty
        ? widget.qrList
        : List.filled(1, '(QR tidak tersedia)');

    const double padMm = 6;
    final pad = padMm * PdfPageFormat.mm;

    for (int i = 0; i < tickets.length; i++) {
      final qrData = tickets[i];

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          build: (ctx) {
            return pw.Padding(
              padding: pw.EdgeInsets.all(pad),
              child: pw.Center(
                child: pw.Column(
                  mainAxisSize: pw.MainAxisSize.min,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    // EVENT
                    pw.Text(
                      widget.eventName,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      maxLines: 2,
                    ),

                    pw.SizedBox(height: 4),

                    // TANGGAL
                    pw.Text(
                      'Tgl: $purchasedText WIB',
                      style: const pw.TextStyle(fontSize: 9),
                      textAlign: pw.TextAlign.center,
                    ),

                    pw.SizedBox(height: 6),
                    pw.Divider(thickness: 0.6),
                    pw.SizedBox(height: 6),

                    // TIKET X/Y
                    pw.Text(
                      'Tiket ${i + 1}/${tickets.length}',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),

                    pw.SizedBox(height: 8),

                    // ✅ QR 50mm x 50mm (tanpa text)
                    pw.Container(
                      width: qrSizeMm * PdfPageFormat.mm,
                      height: qrSizeMm * PdfPageFormat.mm,
                      child: pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data: qrData,
                        drawText: false,
                      ),
                    ),

                    pw.SizedBox(height: 8),

                    pw.Divider(thickness: 0.6),
                    pw.SizedBox(height: 6),

                    pw.Text(
                      'Scan di gate',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),

                    pw.SizedBox(height: 6),
                    pw.Text(
                      'Funderland',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    return pdf;
  }
}
