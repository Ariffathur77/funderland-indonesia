import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/auth_repository.dart';
import 'package:timezone/timezone.dart' as tz;

class BookingRepository {
  final ApiClient _apiClient;
  final AuthRepository _authRepository;

  BookingRepository({
    required ApiClient apiClient,
    required AuthRepository authRepository,
  }) : _apiClient = apiClient,
       _authRepository = authRepository;

  DateTime _parseToJakartaTime(String? dateTimeString) {
    final jakarta = tz.getLocation('Asia/Jakarta');

    if (dateTimeString == null || dateTimeString.isEmpty) {
      return tz.TZDateTime.now(jakarta);
    }

    try {
      final dt = DateTime.parse(dateTimeString);
      return tz.TZDateTime.from(dt, jakarta);
    } catch (_) {
      return tz.TZDateTime.now(jakarta);
    }
  }

  Future<BookingResponse> createBooking(BookingData bookingData) async {
    final response = await _apiClient.post(
      '/bookings',
      body: bookingData.toJson(),
    );

    BookingResponse bookingResponse;
    try {
      bookingResponse = BookingResponse.fromJson(response);
    } catch (e) {
      final data =
          (response is Map<String, dynamic> && response['data'] != null)
          ? response['data']
          : response;

      bookingResponse = BookingResponse(
        id: (data is Map && data['id'] != null) ? data['id'] : 0,
        orderId: (data is Map && data['order_id'] != null)
            ? data['order_id'].toString()
            : '',
        eventId: (data is Map && data['event_management_id'] != null)
            ? data['event_management_id']
            : ((data is Map && data['event_id'] != null)
                  ? data['event_id']
                  : 0),
        status: (response is Map && response['status'] != null)
            ? response['status'].toString()
            : ((data is Map && data['status'] != null)
                  ? data['status'].toString()
                  : 'unknown'),
        createdAt: DateTime.now(),
      );
    }

    // fallback redirectUrl
    if (bookingResponse.redirectUrl == null &&
        response is Map<String, dynamic>) {
      const possibleUrlFields = [
        'redirect_url',
        'redirectUrl',
        'payment_url',
        'paymentUrl',
        'url',
        'checkout_url',
        'checkoutUrl',
      ];

      String? found;
      for (final f in possibleUrlFields) {
        final v = response[f];
        if (v is String && v.isNotEmpty) {
          found = v;
          break;
        }
      }

      if (found == null && response['payment'] is Map<String, dynamic>) {
        final payment = response['payment'] as Map<String, dynamic>;
        for (final f in possibleUrlFields) {
          final v = payment[f];
          if (v is String && v.isNotEmpty) {
            found = v;
            break;
          }
        }
      }

      if (found != null) {
        bookingResponse = BookingResponse(
          id: bookingResponse.id,
          orderId: bookingResponse.orderId,
          eventId: bookingResponse.eventId,
          status: bookingResponse.status,
          redirectUrl: found,
          createdAt: bookingResponse.createdAt,
          eventManagement: bookingResponse.eventManagement,
          totalAmount: bookingResponse.totalAmount,
        );
      }
    }

    return bookingResponse;
  }

  Future<BookingResponse> getBooking(String orderId) async {
    final response = await _apiClient.get('/bookings/$orderId');
    return BookingResponse.fromJson(response);
  }

  // =========================
  // TRANSACTIONS (sesuai model baru)
  // =========================

  Future<List<Transaction>> getTransactions({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final allTransactions = await _getTransactionsFromTransactions();

    List<Transaction> filtered = allTransactions;

    if (searchQuery != null && searchQuery.isNotEmpty) {
      final q = searchQuery.toLowerCase();
      filtered = filtered.where((tx) {
        final cashier = (tx.cashierName ?? '').toLowerCase();
        final phone = (tx.customerPhone ?? '').toLowerCase();
        final customer = (tx.customerName ?? '').toLowerCase();
        final orderId = (tx.orderId ?? tx.id).toLowerCase();
        final method = (tx.paymentMethod ?? '').toLowerCase();
        final status = tx.paymentStatus.toLowerCase();

        return cashier.contains(q) ||
            phone.contains(q) ||
            customer.contains(q) ||
            orderId.contains(q) ||
            method.contains(q) ||
            status.contains(q);
      }).toList();
    }

    if (startDate != null) {
      filtered = filtered
          .where((tx) => !tx.transactionDate.isBefore(startDate))
          .toList();
    }

    if (endDate != null) {
      filtered = filtered
          .where((tx) => !tx.transactionDate.isAfter(endDate))
          .toList();
    }

    return filtered;
  }

  Future<List<Transaction>> _getTransactionsFromTransactions() async {
    try {
      final response = await _apiClient.get('/transactions');

      final List<dynamic> list = _extractList(response);

      final result = <Transaction>[];
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          // pastikan transactionDate kebaca kalau backend kirim created_at
          final normalized = Map<String, dynamic>.from(item);
          normalized['transaction_date'] =
              normalized['transaction_date'] ??
              normalized['transactionDate'] ??
              normalized['created_at'];

          // kalau masih string date, model Transaction.fromJson akan parse
          result.add(Transaction.fromJson(normalized));
        }
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  Future<Transaction> getTransactionById(String id) async {
    // backend kamu tidak punya endpoint /transactions/:id pada code sebelumnya
    // jadi kita cari dari list /transactions dulu
    try {
      final response = await _apiClient.get('/transactions');
      final list = _extractList(response);

      Map<String, dynamic>? found;
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final oid =
              item['order_id']?.toString() ?? item['orderId']?.toString();
          final rid = item['id']?.toString();
          if (oid == id || rid == id) {
            found = item;
            break;
          }
        }
      }

      if (found != null) {
        final normalized = Map<String, dynamic>.from(found);
        normalized['transaction_date'] =
            normalized['transaction_date'] ??
            normalized['transactionDate'] ??
            normalized['created_at'];

        // kalau backend kirim timezone jakarta, optional convert
        final raw = normalized['transaction_date']?.toString();
        if (raw != null && raw.isNotEmpty) {
          normalized['transaction_date'] = _parseToJakartaTime(
            raw,
          ).toIso8601String();
        }

        return Transaction.fromJson(normalized);
      }

      // fallback ke dashboard
      return await _getTransactionFromDashboard(id);
    } catch (_) {
      return await _getTransactionFromDashboard(id);
    }
  }

  Future<Transaction> _getTransactionFromDashboard(String id) async {
    await _authRepository.getCurrentUser();

    final response = await _apiClient.get('/dashboard/recent-transactions');
    final list = _extractList(response);

    // dashboard model mungkin beda, tapi kita coba:
    // 1) parse via RecentTransaction
    // 2) lalu map ke Transaction (model baru)
    for (final item in list) {
      if (item is Map<String, dynamic>) {
        try {
          final recent = RecentTransaction.fromJson(item);

          final orderId = recent.orderId?.toString();
          if (orderId == id) {
            final txDate =
                (recent.transactionDate ?? recent.createdAt ?? DateTime.now());

            return Transaction(
              id: orderId ?? id,
              transactionDate: txDate,
              paymentStatus: (recent.status ?? 'unknown').toString(),
              cashierName: null,
              customerName: null,
              grandTotal: recent.totalAmount?.toInt(),
              paymentMethod: recent.paymentMethod?.toString(),
              customerPhone: recent.customerPhone?.toString(),
              orderId: orderId,
            );
          }
        } catch (_) {
          // ignore, fallback try direct
        }

        // 2) direct try Transaction.fromJson
        final oid = item['order_id']?.toString() ?? item['orderId']?.toString();
        final rid = item['id']?.toString();
        if (oid == id || rid == id) {
          final normalized = Map<String, dynamic>.from(item);
          normalized['transaction_date'] =
              normalized['transaction_date'] ??
              normalized['transactionDate'] ??
              normalized['created_at'];
          return Transaction.fromJson(normalized);
        }
      }
    }

    throw Exception('Transaction with ID $id not found');
  }

  List<dynamic> _extractList(dynamic response) {
    if (response is List) return response;

    if (response is Map<String, dynamic>) {
      final data = response['data'];
      if (data is List) return data;

      if (data is Map<String, dynamic> && data['transactions'] is List) {
        return data['transactions'] as List;
      }

      if (response['transactions'] is List) {
        return response['transactions'] as List;
      }
    }

    return [];
  }

  /// Get sales report from backend API
  Future<dynamic> getSalesReport(Map<String, String> queryParameters) async {
    return _apiClient.getSalesReport(queryParameters);
  }

  Future<PayBookingResponse> payBooking(String orderId) async {
    final response = await _apiClient.post('/bookings/$orderId/pay', body: {});
    final data = (response is Map<String, dynamic> && response['data'] != null)
        ? response['data']
        : response;

    return PayBookingResponse.fromJson(data as Map<String, dynamic>);
  }
}
