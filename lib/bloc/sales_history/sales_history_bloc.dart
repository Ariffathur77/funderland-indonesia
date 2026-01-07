import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class SalesHistoryBloc extends Bloc<SalesHistoryEvent, SalesHistoryState> {
  final BookingRepository bookingRepository;

  SalesHistoryBloc({required this.bookingRepository})
    : super(SalesHistoryInitial()) {
    on<LoadSalesHistory>(_onLoadSalesHistory);
    on<LoadSalesDetail>(_onLoadSalesDetail);
    on<PrintTickets>(_onPrintTickets);
    on<ShareTicketsViaWhatsApp>(_onShareTicketsViaWhatsApp);
    on<ExportSalesReportToPdf>(_onExportSalesReportToPdf);
  }

  Future<void> _onLoadSalesHistory(
    LoadSalesHistory event,
    Emitter<SalesHistoryState> emit,
  ) async {
    emit(SalesHistoryLoading());
    try {
      final transactions = await bookingRepository.getTransactions(
        searchQuery: event.searchQuery,
        startDate: event.startDate,
        endDate: event.endDate,
      );
      emit(SalesHistoryLoaded(transactions: transactions));
    } catch (e) {
      emit(SalesHistoryError(message: e.toString()));
    }
  }

  Future<void> _onLoadSalesDetail(
    LoadSalesDetail event,
    Emitter<SalesHistoryState> emit,
  ) async {
    emit(SalesHistoryLoading());
    try {
      final transaction = await bookingRepository.getTransactionById(
        event.salesId,
      );
      emit(SalesDetailLoaded(transaction: transaction));
    } catch (e) {
      emit(SalesHistoryError(message: e.toString()));
    }
  }

  Future<void> _onPrintTickets(
    PrintTickets event,
    Emitter<SalesHistoryState> emit,
  ) async {
    try {
      final transaction = await bookingRepository.getTransactionById(
        event.salesId,
      );

      final ticketText = _generateReceiptText(transaction);

      await Share.share(
        ticketText,
        subject: 'Transaksi ${transaction.orderId ?? transaction.id}',
      );

      emit(PrintSuccess(message: 'Struk berhasil dibagikan untuk print'));
    } catch (e) {
      emit(SalesHistoryError(message: 'Gagal print: ${e.toString()}'));
    }
  }

  Future<void> _onShareTicketsViaWhatsApp(
    ShareTicketsViaWhatsApp event,
    Emitter<SalesHistoryState> emit,
  ) async {
    try {
      final transaction = await bookingRepository.getTransactionById(
        event.salesId,
      );

      final message = _generateWhatsAppMessage(transaction);
      final encodedMessage = Uri.encodeComponent(message);

      final whatsappUrl =
          'https://wa.me/${event.phoneNumber}?text=$encodedMessage';

      final uri = Uri.parse(whatsappUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        emit(ShareSuccess(message: 'Berhasil dibuka ke WhatsApp'));
      } else {
        emit(SalesHistoryError(message: 'WhatsApp tidak terinstall'));
      }
    } catch (e) {
      emit(SalesHistoryError(message: 'Gagal kirim WhatsApp: ${e.toString()}'));
    }
  }

  Future<void> _onExportSalesReportToPdf(
    ExportSalesReportToPdf event,
    Emitter<SalesHistoryState> emit,
  ) async {
    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          build: (context) => [
            pw.Center(
              child: pw.Text(
                'Laporan Penjualan',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 16),
            // ignore: deprecated_member_use
            pw.Table.fromTextArray(
              headers: const [
                'No',
                'Tanggal',
                'Order ID',
                'Kasir',
                'Total (Rp)',
                'Status',
              ],
              data: [
                for (int i = 0; i < event.transactions.length; i++)
                  [
                    '${i + 1}',
                    event.transactions[i].transactionDate.toString(),
                    (event.transactions[i].orderId ?? event.transactions[i].id),
                    (event.transactions[i].cashierName ?? '-'),
                    (event.transactions[i].grandTotal?.toString() ?? '-'),
                    event.transactions[i].paymentStatus,
                  ],
              ],
            ),
          ],
        ),
      );

      final output = await getTemporaryDirectory();
      final file = File('${output.path}/laporan_penjualan.pdf');
      await file.writeAsBytes(await pdf.save());

      await Share.shareXFiles([XFile(file.path)]);
      emit(PdfExportSuccess(filePath: file.path));
    } catch (e) {
      emit(PdfExportError(message: 'Gagal membuat PDF: ${e.toString()}'));
    }
  }

  // =========================
  // HELPERS (sesuai model baru)
  // =========================

  String _generateReceiptText(Transaction tx) {
    final b = StringBuffer();
    b.writeln('STRUK TRANSAKSI');
    b.writeln('================');
    b.writeln('Order ID : ${tx.orderId ?? tx.id}');
    b.writeln('Tanggal  : ${tx.transactionDate}');
    b.writeln('Kasir    : ${tx.cashierName ?? "-"}');
    b.writeln('Customer : ${tx.customerName ?? "-"}');
    b.writeln('Phone    : ${tx.customerPhone ?? "-"}');
    b.writeln('Metode   : ${tx.paymentMethod ?? "-"}');
    b.writeln('Status   : ${tx.paymentStatus}');
    b.writeln('Total    : Rp ${tx.grandTotal?.toString() ?? "-"}');
    b.writeln('');
    b.writeln('Terima kasih!');
    return b.toString();
  }

  String _generateWhatsAppMessage(Transaction tx) {
    // karena model baru tidak punya QR Codes,
    // kita kirim ringkasan transaksi
    return [
      'STRUK TRANSAKSI',
      'Order ID: ${tx.orderId ?? tx.id}',
      'Tanggal: ${tx.transactionDate}',
      'Kasir: ${tx.cashierName ?? "-"}',
      'Customer: ${tx.customerName ?? "-"}',
      'Phone: ${tx.customerPhone ?? "-"}',
      'Metode: ${tx.paymentMethod ?? "-"}',
      'Status: ${tx.paymentStatus}',
      'Total: Rp ${tx.grandTotal?.toString() ?? "-"}',
    ].join('\n');
  }
}
