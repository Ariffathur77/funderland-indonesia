import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';

import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
import 'package:funderland_indonesia/repositories/customer_auth_repository.dart';

class CustomerSalesHistoryBloc
    extends Bloc<CustomerSalesHistoryEvent, CustomerSalesHistoryState> {
  final CustomerAuthRepository customerAuthRepository;

  CustomerSalesHistoryBloc({required this.customerAuthRepository})
    : super(CustomerSalesHistoryInitial()) {
    on<LoadCustomerSalesHistory>(_onLoadCustomerSalesHistory);
    on<LoadCustomerSalesDetail>(_onLoadCustomerSalesDetail);
    on<DownloadCustomerTickets>(_onDownloadCustomerTickets);
    on<SendCustomerTicketViaWhatsApp>(_onSendCustomerTicketViaWhatsApp);
  }

  /// ---------------------------------------------------------------------------
  /// LOAD HISTORY
  /// ---------------------------------------------------------------------------
  Future<void> _onLoadCustomerSalesHistory(
    LoadCustomerSalesHistory event,
    Emitter<CustomerSalesHistoryState> emit,
  ) async {
    emit(CustomerSalesHistoryLoading());
    try {
      // Get current logged-in customer info
      final currentUser = await customerAuthRepository.getCurrentUser();
      if (currentUser == null) {
        emit(
          CustomerSalesHistoryError(
            message: 'User tidak ditemukan. Silakan login kembali.',
          ),
        );
        return;
      }

      final transactions = await customerAuthRepository.getCustomerTransactions(
        searchQuery: event.searchQuery,
        startDate: event.startDate,
        endDate: event.endDate,
      );

      final filteredTransactions = transactions.where((tx) {
        final txUserName = tx['user']?['name']?.toString();
        final txUserPhone =
            tx['user']?['phone']?.toString() ??
            tx['customer_phone']?.toString();
        final belongsToCurrentUser =
            (txUserName == currentUser.name) ||
            (txUserPhone == currentUser.phone);

        if (!belongsToCurrentUser) {
        } else {}

        return belongsToCurrentUser;
      }).toList();

      // Debug: Show sample filtered transactions
      if (filteredTransactions.isNotEmpty) {}

      final customerTransactions = filteredTransactions
          .map<CustomerTransaction?>((tx) {
            try {
              return CustomerTransaction.fromJson(tx);
            } catch (e) {
              return null;
            }
          })
          .whereType<CustomerTransaction>()
          .toList();

      emit(CustomerSalesHistoryLoaded(transactions: customerTransactions));
    } catch (e) {
      emit(CustomerSalesHistoryError(message: e.toString()));
    }
  }

  /// ---------------------------------------------------------------------------
  /// LOAD DETAIL
  /// ---------------------------------------------------------------------------
  Future<void> _onLoadCustomerSalesDetail(
    LoadCustomerSalesDetail event,
    Emitter<CustomerSalesHistoryState> emit,
  ) async {
    emit(CustomerSalesHistoryLoading());
    try {
      // Get current logged-in customer info
      final currentUser = await customerAuthRepository.getCurrentUser();
      if (currentUser == null) {
        emit(
          CustomerSalesHistoryError(
            message: 'User tidak ditemukan. Silakan login kembali.',
          ),
        );
        return;
      }

      // Fetch transaction detail from API
      final detail = await customerAuthRepository.getCustomerTransactionById(
        event.salesId,
      );
      // Validate that this transaction belongs to the current customer
      final txUserName = detail['customer_name']?.toString();
      final txUserPhone = detail['customer_phone']?.toString();

      final belongsToCurrentUser =
          (txUserName == currentUser.name) ||
          (txUserPhone == currentUser.phone);

      if (!belongsToCurrentUser) {
        emit(
          CustomerSalesHistoryError(
            message: 'Anda tidak memiliki akses ke transaksi ini.',
          ),
        );
        return;
      }

      final transaction = CustomerTransaction.fromJson(detail);

      emit(CustomerSalesDetailLoaded(transaction: transaction));
    } catch (e) {
      emit(CustomerSalesHistoryError(message: e.toString()));
    }
  }

  /// ---------------------------------------------------------------------------
  /// DOWNLOAD TICKET
  /// ---------------------------------------------------------------------------
  Future<void> _onDownloadCustomerTickets(
    DownloadCustomerTickets event,
    Emitter<CustomerSalesHistoryState> emit,
  ) async {
    try {
      // Get current logged-in customer info
      final currentUser = await customerAuthRepository.getCurrentUser();
      if (currentUser == null) {
        emit(
          CustomerSalesHistoryError(
            message: 'User tidak ditemukan. Silakan login kembali.',
          ),
        );
        return;
      }
      // Create a basic customer transaction for download without fetching detail
      final transaction = CustomerTransaction(
        id: event.salesId,
        transactionDate: DateTime.now(),
        grandTotal: 0,
        paymentStatus: 'unknown',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        details: [],
        orderId: event.salesId,
      );

      // Instead of sharing text, we'll emit a success state with the transaction
      // The UI can then display QR codes directly
      emit(
        CustomerDownloadSuccess(
          message: 'Tiket siap ditampilkan',
          transaction: transaction,
        ),
      );
    } catch (e) {
      emit(CustomerSalesHistoryError(message: 'Gagal download tiket: $e'));
    }
  }

  /// ---------------------------------------------------------------------------
  /// HELPER: GENERATE WHATSAPP BARCODE MESSAGE
  /// ---------------------------------------------------------------------------
  String generateWhatsAppBarcodeMessage(CustomerTransaction transaction) {
    // Return the event name for WhatsApp caption
    return transaction.eventName;
  }

  /// ---------------------------------------------------------------------------
  /// SEND TICKET VIA WHATSAPP
  /// ---------------------------------------------------------------------------
  Future<void> _onSendCustomerTicketViaWhatsApp(
    SendCustomerTicketViaWhatsApp event,
    Emitter<CustomerSalesHistoryState> emit,
  ) async {
    try {
      await customerAuthRepository.sendTicketBarcodeViaWhatsApp(
        transactionId: event.salesId,
        customerPhone: event.customerPhone,
        barcodeMessage: event.barcodeMessage,
      );
    } catch (e) {
      rethrow;
    }
  }
}
