import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class SalesHistoryBloc extends Bloc<SalesHistoryEvent, SalesHistoryState> {
  final BookingRepository bookingRepository;

  // ✅ cache per-mode
  final Map<SalesHistoryMode, List<Transaction>> _cacheMap = {};
  final Map<SalesHistoryMode, bool> _loadedMap = {};

  List<Transaction> _cacheOf(SalesHistoryMode m) => _cacheMap[m] ?? const [];
  bool _loadedOf(SalesHistoryMode m) => _loadedMap[m] ?? false;

  void _setCache(SalesHistoryMode m, List<Transaction> v) {
    _cacheMap[m] = v;
    _loadedMap[m] = true;
  }

  SalesHistoryBloc({required this.bookingRepository})
    : super(SalesHistoryInitial()) {
    on<LoadSalesHistory>(_onLoadSalesHistory);
    on<LoadSalesDetail>(_onLoadSalesDetail);
    on<PrintTickets>(_onPrintTickets);
    on<ShareTicketsViaWhatsApp>(_onShareTicketsViaWhatsApp);
    on<ExportSalesReportToPdf>(_onExportSalesReportToPdf);
    on<ClearSalesHistoryCache>(_onClearCache);
  }

  // =========================
  // LOAD SALES HISTORY
  // =========================
  Future<void> _onLoadSalesHistory(
    LoadSalesHistory event,
    Emitter<SalesHistoryState> emit,
  ) async {
    // kalau navigasi page biasa => jangan shimmer full
    if (state is SalesHistoryLoaded && !event.fetchAll) {
      emit((state as SalesHistoryLoaded).copyWith(isLoadingMore: true));
    } else {
      emit(SalesHistoryLoading());
    }

    try {
      final mode = event.mode;

      // ✅ fetch sekali per mode (atau forced)
      final bool needFetch =
          !_loadedOf(mode) ||
          event.forceRefresh ||
          _cacheOf(mode).isEmpty ||
          (event.searchQuery != null && event.searchQuery!.trim().isNotEmpty);

      if (needFetch) {
        // ✅ batas aman supaya gak nabrak 100k
        // (kalau butuh > 10k, solusi terbaik: server-side export atau server paging)
        const int kMaxFetchLimit = 10000;

        // kalau fetchAll (export) => ambil sebanyak pageSize (dibatasi max)
        // kalau bukan => ambil "lebih banyak" biar paging client-side enak
        final int requested = (event.pageSize <= 0 ? 20 : event.pageSize);
        final int bigLimit = event.fetchAll
            ? requested.clamp(1, kMaxFetchLimit)
            : (requested * 20).clamp(100, kMaxFetchLimit);

        late final List<Transaction> raw;

        if (mode == SalesHistoryMode.checkin) {
          raw = await bookingRepository.getCheckinTransactions(
            searchQuery: null,
            locationId: event.locationId,
            limit: bigLimit,
          );
        } else if (mode == SalesHistoryMode.paid) {
          // ✅ Use /reports/transactions endpoint for laporan penjualan
          // This endpoint has ticket_quantity and companion_quantity fields
          // Note: /reports/transactions requires start_date and end_date parameters
          // If not provided, use a wide date range to get all transactions
          String? startDateStr;
          String? endDateStr;

          if (event.startDate != null && event.endDate != null) {
            startDateStr = event.startDate!.toIso8601String().split('T').first;
            endDateStr = event.endDate!.toIso8601String().split('T').first;
          } else {
            // Default: last 30 days for Riwayat Penjualan
            final now = DateTime.now();
            final thirtyDaysAgo = now.subtract(const Duration(days: 30));
            startDateStr = thirtyDaysAgo.toIso8601String().split('T').first;
            endDateStr = now.toIso8601String().split('T').first;
          }

          // ✅ Use pagination method if fetchAll (export) to get more than 500 records
          if (event.fetchAll) {
            // Note: Progress will be shown via UI progress message
            // The bloc doesn't have message parameter in SalesHistoryLoading

            raw = await bookingRepository.getAllPaidTransactionsWithPagination(
              searchQuery: null,
              locationId: event.locationId,
              maxTotal: bigLimit, // Use the calculated limit (up to 10000)
              pageSize: 500, // Server limit per page
              startDate: startDateStr,
              endDate: endDateStr,
            );
          } else {
            raw = await bookingRepository.getPaidTransactions(
              searchQuery: event.searchQuery, // ← ubah ini
              locationId: event.locationId,
              limit: bigLimit,
              startDate: startDateStr,
              endDate: endDateStr,
            );
          }
        } else {
          raw = await bookingRepository.getAllTransactions(
            searchQuery: null,
            locationId: event.locationId,
            limit: bigLimit,
          );
        }

        // Kalau search mode, jangan simpan ke cache utama
        // supaya saat user clear search, data lengkap di-fetch ulang
        if (event.searchQuery == null || event.searchQuery!.trim().isEmpty) {
          _setCache(mode, List.of(raw));
        }
      }

      // ✅ apply filters client-side
      final filtered = _applyClientFilters(
        _cacheOf(mode),
        mode: mode,
        searchQuery: event.searchQuery,
        start: event.startDate,
        end: event.endDate,
        currentUserName: event.currentUserName,
        currentUserPhone: event.currentUserPhone,
      );

      // ✅ sort
      filtered.sort((a, b) {
        final DateTime da = (mode == SalesHistoryMode.checkin)
            ? (a.checkinAt ?? a.transactionDate)
            : a.transactionDate;
        final DateTime db = (mode == SalesHistoryMode.checkin)
            ? (b.checkinAt ?? b.transactionDate)
            : b.transactionDate;
        return db.compareTo(da);
      });

      final totalCount = filtered.length;

      // ✅ NEW: kalau fetchAll (export) => return semua data filtered, tanpa paging
      if (event.fetchAll) {
        emit(
          SalesHistoryLoaded(
            transactions: List<Transaction>.of(filtered),
            currentPage: 1,
            totalPages: 1,
            totalCount: totalCount,
            pageSize: totalCount <= 0 ? 1 : totalCount,
            hasMore: false,
            isLoadingMore: false,
          ),
        );
        return;
      }

      // pagination normal
      final pageSize = event.pageSize <= 0 ? 20 : event.pageSize;
      final totalPages = (totalCount / pageSize).ceil().clamp(1, 999999);
      final currentPage = event.page.clamp(1, totalPages);

      final startIndex = (currentPage - 1) * pageSize;
      final endIndex = (startIndex + pageSize).clamp(0, totalCount);

      final pageItems = (startIndex >= 0 && startIndex < totalCount)
          ? filtered.sublist(startIndex, endIndex)
          : <Transaction>[];

      emit(
        SalesHistoryLoaded(
          transactions: pageItems,
          currentPage: currentPage,
          totalPages: totalPages,
          totalCount: totalCount,
          pageSize: pageSize,
          hasMore: currentPage < totalPages,
          isLoadingMore: false,
        ),
      );
    } catch (e) {
      emit(SalesHistoryError(message: e.toString()));
    }
  }

  List<Transaction> _applyClientFilters(
    List<Transaction> txs, {
    required SalesHistoryMode mode,
    String? searchQuery,
    DateTime? start,
    DateTime? end,
    String? currentUserName,
    String? currentUserPhone,
  }) {
    final q = (searchQuery ?? '').trim().toLowerCase();

    DateTime toWib(DateTime dt) {
      final utc = dt.isUtc ? dt : dt.toUtc();
      return utc.add(const Duration(hours: 7));
    }

    bool matchDate(Transaction t) {
      if (start == null && end == null) return true;

      final base = (mode == SalesHistoryMode.checkin)
          ? (t.checkinAt ?? t.transactionDate)
          : t.transactionDate;
      final dt = toWib(base);

      if (start != null) {
        final s = DateTime(start.year, start.month, start.day);
        if (dt.isBefore(s)) return false;
      }

      if (end != null) {
        final e = DateTime(end.year, end.month, end.day, 23, 59, 59, 999);
        if (dt.isAfter(e)) return false;
      }

      return true;
    }

    bool matchSearch(Transaction t) {
      if (q.isEmpty) return true;

      final cashier = (t.cashierName ?? '').toLowerCase();
      final customer = (t.customerName ?? '').toLowerCase();
      final phone = (t.customerPhone ?? '').toLowerCase();
      final orderId = (t.orderId ?? '').toLowerCase();
      final id = t.id.toLowerCase();
      final status = t.paymentStatus.toLowerCase();
      final method = (t.paymentMethod ?? '').toLowerCase();

      final eventName = t.eventName.toLowerCase();
      final locationName = t.lokasiName.toLowerCase();

      return cashier.contains(q) ||
          customer.contains(q) ||
          phone.contains(q) ||
          orderId.contains(q) ||
          id.contains(q) ||
          status.contains(q) ||
          method.contains(q) ||
          eventName.contains(q) ||
          locationName.contains(q);
    }

    return txs.where((t) => matchDate(t) && matchSearch(t)).toList();
  }

  Future<void> _onClearCache(
    ClearSalesHistoryCache event,
    Emitter<SalesHistoryState> emit,
  ) async {
    _cacheMap.clear();
    _loadedMap.clear();
    emit(SalesHistoryInitial());
  }

  // =========================
  // LOAD SALES DETAIL
  // =========================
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

  // =========================
  // PRINT TICKETS
  // =========================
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

  // =========================
  // SHARE VIA WHATSAPP
  // =========================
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

      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (ok) {
        emit(ShareSuccess(message: 'Berhasil dibuka ke WhatsApp'));
      } else {
        emit(SalesHistoryError(message: 'Gagal membuka WhatsApp'));
      }
    } catch (e) {
      emit(SalesHistoryError(message: 'Gagal kirim WhatsApp: ${e.toString()}'));
    }
  }

  // =========================
  // EXPORT PDF (legacy event)
  // =========================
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
                    (event.transactions[i].orderId ?? event.transactions[i].id)
                        .toString(),
                    (event.transactions[i].cashierName ?? '-').toString(),
                    (event.transactions[i].grandTotal?.toString() ?? '-'),
                    event.transactions[i].paymentStatus.toString(),
                  ],
              ],
            ),
          ],
        ),
      );

      final Uint8List bytes = Uint8List.fromList(await pdf.save());
      const fileName = 'laporan_penjualan.pdf';

      final xfile = XFile.fromData(
        bytes,
        mimeType: 'application/pdf',
        name: fileName,
      );

      await Share.shareXFiles(
        [xfile],
        subject: 'Laporan Penjualan',
        text: kIsWeb ? 'Laporan penjualan (PDF)' : null,
      );

      emit(const PdfExportSuccess(filePath: fileName));
    } catch (e) {
      emit(PdfExportError(message: 'Gagal membuat PDF: ${e.toString()}'));
    }
  }

  // =========================
  // HELPERS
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
