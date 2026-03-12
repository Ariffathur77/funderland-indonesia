import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
import 'package:funderland_indonesia/repositories/customer_auth_repository.dart';

class CustomerSalesHistoryBloc
    extends Bloc<CustomerSalesHistoryEvent, CustomerSalesHistoryState> {
  final CustomerAuthRepository customerAuthRepository;

  /// Kalau false: saat customer belum login, bloc tidak akan emit error (biar staff flow aman)
  final bool strictCustomerAuth;

  CustomerSalesHistoryBloc({
    required this.customerAuthRepository,
    this.strictCustomerAuth = true,
  }) : super(CustomerSalesHistoryInitial()) {
    on<LoadCustomerSalesHistory>(_onLoadCustomerSalesHistory);
    on<LoadCustomerSalesDetail>(_onLoadCustomerSalesDetail);
    on<DownloadCustomerTickets>(_onDownloadCustomerTickets);
    on<SendCustomerTicketViaWhatsApp>(_onSendCustomerTicketViaWhatsApp);
    on<ResetCustomerSalesHistory>(_onResetCustomerSalesHistory);
  }

  // =========================
  // Helpers
  // =========================
  String _digits(String? s) => (s ?? '').replaceAll(RegExp(r'[^0-9]'), '');

  String _normalizePhone(String? phone) {
    var p = _digits(phone);
    if (p.startsWith('08')) p = '628${p.substring(2)}';
    if (p.startsWith('8')) p = '62$p';
    return p;
  }

  Future<bool> _hasCustomerSession() async {
    try {
      final token = await customerAuthRepository.getCustomerToken();
      return token != null && token.trim().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void _emitUnauthOrError(Emitter<CustomerSalesHistoryState> emit) {
    if (strictCustomerAuth) {
      emit(
        const CustomerSalesHistoryError(
          message: 'User tidak ditemukan. Silakan login kembali.',
        ),
      );
    } else {
      emit(const CustomerSalesHistoryUnauthenticated());
    }
  }

  bool _belongsToCurrentUser(Map<String, dynamic> detail, dynamic currentUser) {
    final userMap = detail['user'];
    if (userMap is Map) {
      final id = userMap['id'];
      if (id != null && currentUser?.id != null) {
        if ('$id' == '${currentUser.id}') return true;
      }
    }

    final txPhone = _normalizePhone(
      detail['customer_phone']?.toString() ??
          (userMap is Map ? userMap['phone']?.toString() : null),
    );
    final curPhone = _normalizePhone(currentUser?.phone?.toString());
    if (txPhone.isNotEmpty && curPhone.isNotEmpty && txPhone == curPhone) {
      return true;
    }

    final txName = (detail['customer_name'] ?? '').toString().trim();
    final curName = (currentUser?.name ?? '').toString().trim();
    if (txName.isNotEmpty && curName.isNotEmpty && txName == curName) {
      return true;
    }

    return false;
  }

  // ===================================================================
  // LOAD HISTORY
  // ===================================================================
  Future<void> _onLoadCustomerSalesHistory(
    LoadCustomerSalesHistory event,
    Emitter<CustomerSalesHistoryState> emit,
  ) async {
    // ✅ jangan emit Loading kalau memang tidak ada sesi customer
    final hasSession = await _hasCustomerSession();
    if (!hasSession) {
      _emitUnauthOrError(emit);
      return;
    }

    emit(CustomerSalesHistoryLoading());

    try {
      final currentUser = await customerAuthRepository.getCurrentUser();
      if (currentUser == null) {
        _emitUnauthOrError(emit);
        return;
      }

      final raw = await customerAuthRepository.getCustomerTransactions(
        searchQuery: event.searchQuery,
        startDate: event.startDate,
        endDate: event.endDate,
      );

      final currentPhone = _normalizePhone(currentUser.phone);
      final currentName = (currentUser.name).trim();

      final out = <CustomerTransaction>[];

      for (final tx in raw) {
        try {
          final m = Map<String, dynamic>.from(tx);

          final userMap = (m['user'] is Map)
              ? Map<String, dynamic>.from(m['user'])
              : null;

          final txCustomerName = (m['customer_name']?.toString() ?? '').trim();
          final txUserName = (userMap?['name']?.toString() ?? '').trim();

          final txPhone = _normalizePhone(
            m['customer_phone']?.toString() ?? userMap?['phone']?.toString(),
          );

          final needFillName = txCustomerName.isEmpty && txUserName.isEmpty;
          final phoneMatch =
              currentPhone.isNotEmpty &&
              txPhone.isNotEmpty &&
              txPhone == currentPhone;

          if (needFillName && phoneMatch && currentName.isNotEmpty) {
            m['customer_name'] = currentName;

            if (userMap != null) {
              final fixedUser = Map<String, dynamic>.from(userMap);
              final fixedUserName = (fixedUser['name']?.toString() ?? '')
                  .trim();
              if (fixedUserName.isEmpty) fixedUser['name'] = currentName;
              m['user'] = fixedUser;
            }
          }

          out.add(CustomerTransaction.fromJson(m));
        } catch (e) {
          print('SKIP TX ITEM: $e');
        }
      }

      emit(CustomerSalesHistoryLoaded(transactions: out));
    } catch (e) {
      String msg = 'Terjadi kesalahan. Coba lagi.';
      if (e is ApiException) {
        msg = e.message; // biasanya sudah dari server
      } else {
        msg = e.toString().replaceFirst('Exception: ', '');
      }
      emit(CustomerSalesHistoryError(message: msg));
    }
  }

  // ===================================================================
  // LOAD DETAIL
  // ===================================================================
  Future<void> _onLoadCustomerSalesDetail(
    LoadCustomerSalesDetail event,
    Emitter<CustomerSalesHistoryState> emit,
  ) async {
    final hasSession = await _hasCustomerSession();
    if (!hasSession) {
      _emitUnauthOrError(emit);
      return;
    }

    emit(CustomerSalesHistoryLoading());

    try {
      final currentUser = await customerAuthRepository.getCurrentUser();
      if (currentUser == null) {
        _emitUnauthOrError(emit);
        return;
      }

      final detail = await customerAuthRepository.getCustomerTransactionById(
        event.salesId,
      );

      final ok = _belongsToCurrentUser(
        Map<String, dynamic>.from(detail),
        currentUser,
      );

      if (!ok) {
        emit(
          const CustomerSalesHistoryError(
            message: 'Anda tidak memiliki akses ke transaksi ini.',
          ),
        );
        return;
      }

      final m = Map<String, dynamic>.from(detail);
      final cn = (m['customer_name']?.toString() ?? '').trim();
      if (cn.isEmpty && (currentUser.name).trim().isNotEmpty) {
        m['customer_name'] = currentUser.name;
      }

      final transaction = CustomerTransaction.fromJson(m);
      emit(CustomerSalesDetailLoaded(transaction: transaction));
    } catch (e) {
      String msg = 'Terjadi kesalahan. Coba lagi.';
      if (e is ApiException) {
        msg = e.message; // biasanya sudah dari server
      } else {
        msg = e.toString().replaceFirst('Exception: ', '');
      }
      emit(CustomerSalesHistoryError(message: msg));
    }
  }

  // ===================================================================
  // DOWNLOAD TICKET
  // ===================================================================
  Future<void> _onDownloadCustomerTickets(
    DownloadCustomerTickets event,
    Emitter<CustomerSalesHistoryState> emit,
  ) async {
    try {
      // ❌ jangan cek currentUser di sini — ini aksi UI saja
      final transaction = CustomerTransaction(
        id: event.salesId,
        transactionDate: DateTime.now(),
        grandTotal: 0,
        paymentStatus: 'unknown',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        details: const [],
        orderId: event.salesId,
      );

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

  // ===================================================================
  // SEND WHATSAPP
  // ===================================================================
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
    } catch (_) {
      rethrow;
    }
  }

  // ===================================================================
  // RESET (Safety Fix #3)
  // ===================================================================
  Future<void> _onResetCustomerSalesHistory(
    ResetCustomerSalesHistory event,
    Emitter<CustomerSalesHistoryState> emit,
  ) async {
    emit(CustomerSalesHistoryInitial());
  }
}
