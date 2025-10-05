import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/sales_event.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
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
  }

  Future<void> _onLoadSalesHistory(
    LoadSalesHistory event,
    Emitter<SalesHistoryState> emit,
  ) async {
    print('SalesHistoryBloc: Loading sales history');
    print(
      'SalesHistoryBloc: Current user - Name: ${event.currentUserName}, Phone: ${event.currentUserPhone}',
    );
    print(
      'SalesHistoryBloc: Filters - Search: ${event.searchQuery}, Start: ${event.startDate}, End: ${event.endDate}',
    );
    emit(SalesHistoryLoading());
    try {
      final salesEvents = await bookingRepository.getSalesEvents(
        currentUserName: event.currentUserName,
        currentUserPhone: event.currentUserPhone,
        searchQuery: event.searchQuery,
        startDate: event.startDate,
        endDate: event.endDate,
      );
      print('SalesHistoryBloc: Loaded ${salesEvents.length} sales events');
      emit(SalesHistoryLoaded(salesEvents: salesEvents));
    } catch (e) {
      print('SalesHistoryBloc: Error loading sales history: $e');
      emit(SalesHistoryError(message: e.toString()));
    }
  }

  Future<void> _onLoadSalesDetail(
    LoadSalesDetail event,
    Emitter<SalesHistoryState> emit,
  ) async {
    print('SalesHistoryBloc: Loading sales detail for ID: ${event.salesId}');
    print(
      'SalesHistoryBloc: Cashier: ${event.cashierName}, Phone: ${event.customerPhone}',
    );
    emit(SalesHistoryLoading());
    try {
      final salesEvent = await bookingRepository.getSalesEventById(
        event.salesId,
        cashierName: event.cashierName,
        customerPhone: event.customerPhone,
      );
      print(
        'SalesHistoryBloc: Successfully loaded sales detail: ${salesEvent.orderId}',
      );
      emit(SalesDetailLoaded(salesEvent: salesEvent));
    } catch (e) {
      print('SalesHistoryBloc: Error loading sales detail: $e');
      emit(SalesHistoryError(message: e.toString()));
    }
  }

  Future<void> _onPrintTickets(
    PrintTickets event,
    Emitter<SalesHistoryState> emit,
  ) async {
    try {
      // Get the sales detail first
      final salesEvent = await bookingRepository.getSalesEventById(
        event.salesId,
      );

      // Generate ticket text for printing
      final ticketText = _generateTicketText(salesEvent);

      // Use share_plus to share/print the ticket text
      await Share.share(
        ticketText,
        subject: 'Tiket Event ${salesEvent.eventName}',
      );

      emit(PrintSuccess(message: 'Tiket berhasil dibagikan untuk print'));
    } catch (e) {
      emit(SalesHistoryError(message: 'Gagal print tiket: ${e.toString()}'));
    }
  }

  Future<void> _onShareTicketsViaWhatsApp(
    ShareTicketsViaWhatsApp event,
    Emitter<SalesHistoryState> emit,
  ) async {
    try {
      // Get the sales detail first
      final salesEvent = await bookingRepository.getSalesEventById(
        event.salesId,
      );

      // Generate WhatsApp message
      final message = _generateWhatsAppMessage(salesEvent);

      // Encode message for URL
      final encodedMessage = Uri.encodeComponent(message);
      final whatsappUrl =
          'https://wa.me/${event.phoneNumber}?text=$encodedMessage';

      // Launch WhatsApp
      if (await canLaunchUrl(Uri.parse(whatsappUrl))) {
        await launchUrl(
          Uri.parse(whatsappUrl),
          mode: LaunchMode.externalApplication,
        );
        emit(ShareSuccess(message: 'Tiket berhasil dikirim via WhatsApp'));
      } else {
        emit(SalesHistoryError(message: 'WhatsApp tidak terinstall'));
      }
    } catch (e) {
      emit(SalesHistoryError(message: 'Gagal kirim WhatsApp: ${e.toString()}'));
    }
  }

  String _generateTicketText(SalesEvent salesEvent) {
    final buffer = StringBuffer();
    buffer.writeln('TIKET EVENT');
    buffer.writeln('================');
    buffer.writeln('Event: ${salesEvent.eventName}');
    buffer.writeln('Tanggal: ${salesEvent.bookingDate}');
    buffer.writeln('Kasir: ${salesEvent.cashierName}');
    buffer.writeln('Total: Rp ${salesEvent.totalAmount}');
    buffer.writeln('Status: ${salesEvent.paymentStatus}');
    buffer.writeln('');
    buffer.writeln('Detail Tiket:');

    for (int i = 0; i < salesEvent.ticketQRCodes.length; i++) {
      final qrCode = salesEvent.ticketQRCodes[i];
      final isCompanion = qrCode.contains('COMPANION');
      buffer.writeln(
        '${i + 1}. ${isCompanion ? 'Pendamping' : 'Tiket'} - $qrCode',
      );
    }

    buffer.writeln('');
    buffer.writeln('Terima kasih telah menggunakan layanan kami!');
    return buffer.toString();
  }

  String _generateWhatsAppMessage(SalesEvent salesEvent) {
    final buffer = StringBuffer();
    buffer.writeln('🔔 *TIKET EVENT ANDA*');
    buffer.writeln('');
    buffer.writeln('📅 *Event:* ${salesEvent.eventName}');
    buffer.writeln('📆 *Tanggal:* ${salesEvent.bookingDate}');
    buffer.writeln('👤 *Kasir:* ${salesEvent.cashierName}');
    buffer.writeln('💰 *Total:* Rp ${salesEvent.totalAmount}');
    buffer.writeln('✅ *Status:* ${salesEvent.paymentStatus}');
    buffer.writeln('');
    buffer.writeln('🎫 *Detail Tiket:*');

    for (int i = 0; i < salesEvent.ticketQRCodes.length; i++) {
      final qrCode = salesEvent.ticketQRCodes[i];
      final isCompanion = qrCode.contains('COMPANION');
      buffer.writeln(
        '• ${isCompanion ? 'Pendamping' : 'Tiket'} ${i + 1}: `$qrCode`',
      );
    }

    buffer.writeln('');
    buffer.writeln('📱 *Tunjukkan QR code ini saat masuk event*');
    buffer.writeln('🙏 *Terima kasih telah menggunakan layanan kami!*');
    return buffer.toString();
  }
}
