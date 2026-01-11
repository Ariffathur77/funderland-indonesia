import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:timezone/timezone.dart' as tz;

class BookingRepository {
  final ApiClient _apiClient;

  BookingRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  DateTime _parseToJakartaTime(String? dateTimeString) {
    final jakarta = tz.getLocation('Asia/Jakarta');

    if (dateTimeString == null || dateTimeString.trim().isEmpty) {
      return tz.TZDateTime.now(jakarta);
    }

    try {
      final dt = DateTime.parse(dateTimeString);
      return tz.TZDateTime.from(dt, jakarta);
    } catch (_) {
      return tz.TZDateTime.now(jakarta);
    }
  }

  Map<String, dynamic>? _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return null;
  }

  /// Ekstrak list dari bermacam response:
  /// - List langsung
  /// - {data:[...]}
  /// - {data:{data:[...]}} (Laravel paginator)
  /// - {data:{items:[...]}}
  /// - {data:{transactions:[...]}}   ✅ sesuai response /dashboard/recent-transactions
  /// - {transactions:[...]}
  List<dynamic> _extractList(dynamic response) {
    if (response is List) return response;

    final root = _asMap(response);
    if (root == null) return const [];

    final data = root['data'];

    // {data:[...]}
    if (data is List) return data;

    // {data:{...}}
    final dataMap = _asMap(data);
    if (dataMap != null) {
      // Laravel paginator {data:{data:[...]}}
      final inner = dataMap['data'];
      if (inner is List) return inner;

      final items = dataMap['items'];
      if (items is List) return items;

      // ✅ INI YANG SESUAI API KAMU:
      final tx = dataMap['transactions'];
      if (tx is List) return tx;

      // optional: kalau suatu saat backend berubah
      final recent = dataMap['recent_transactions'];
      if (recent is List) return recent;

      final recent2 = dataMap['recentTransactions'];
      if (recent2 is List) return recent2;
    }

    // {transactions:[...]}
    if (root['transactions'] is List) return root['transactions'] as List;

    // {recent_transactions:[...]}
    if (root['recent_transactions'] is List) {
      return root['recent_transactions'] as List;
    }

    // {recentTransactions:[...]}
    if (root['recentTransactions'] is List)
      return root['recentTransactions'] as List;

    return const [];
  }

  /// Extract object (map) from response:
  /// - {data:{...}}
  /// - {...}
  Map<String, dynamic>? _extractObject(dynamic response) {
    final root = _asMap(response);
    if (root == null) return null;

    final data = root['data'];
    final dataMap = _asMap(data);
    if (dataMap != null) return dataMap;

    // kalau root sendiri object data
    if (root.containsKey('id') || root.containsKey('order_id')) return root;

    return root;
  }

  // =========================
  // BOOKING
  // =========================
  Future<BookingResponse> createBooking(BookingData bookingData) async {
    final response = await _apiClient.post(
      '/bookings',
      body: bookingData.toJson(),
      useCustomerToken: true,
    );

    BookingResponse bookingResponse;
    try {
      bookingResponse = BookingResponse.fromJson(response);
    } catch (_) {
      final obj = _extractObject(response) ?? const <String, dynamic>{};

      bookingResponse = BookingResponse(
        id: (obj['id'] is int)
            ? obj['id'] as int
            : int.tryParse('${obj['id']}') ?? 0,
        orderId:
            obj['order_id']?.toString() ?? obj['orderId']?.toString() ?? '',
        eventId: (obj['event_management_id'] is int)
            ? obj['event_management_id'] as int
            : (obj['event_id'] is int)
            ? obj['event_id'] as int
            : int.tryParse(
                    '${obj['event_management_id'] ?? obj['event_id'] ?? 0}',
                  ) ??
                  0,
        status: obj['status']?.toString() ?? 'unknown',
        createdAt: DateTime.now(),
      );
    }

    // fallback redirectUrl (kadang di root / data / payment)
    final root = _asMap(response);
    if (bookingResponse.redirectUrl == null && root != null) {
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

      // root
      for (final f in possibleUrlFields) {
        final v = root[f];
        if (v is String && v.isNotEmpty) {
          found = v;
          break;
        }
      }

      // data
      if (found == null) {
        final dataMap = _asMap(root['data']);
        if (dataMap != null) {
          for (final f in possibleUrlFields) {
            final v = dataMap[f];
            if (v is String && v.isNotEmpty) {
              found = v;
              break;
            }
          }
        }
      }

      // payment
      if (found == null) {
        final payment =
            _asMap(root['payment']) ?? _asMap(_asMap(root['data'])?['payment']);
        if (payment != null) {
          for (final f in possibleUrlFields) {
            final v = payment[f];
            if (v is String && v.isNotEmpty) {
              found = v;
              break;
            }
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
    final response = await _apiClient.get(
      '/bookings/$orderId',
      useCustomerToken: true,
    );

    final obj = _extractObject(response);
    if (obj != null && (obj.containsKey('id') || obj.containsKey('order_id'))) {
      // normalize agar BookingResponse.fromJson tetap bisa
      return BookingResponse.fromJson({
        'status': 'success',
        'message': '',
        'data': obj,
      });
    }

    return BookingResponse.fromJson(response);
  }

  Future<PayBookingResponse> payBooking(String orderId) async {
    final response = await _apiClient.post(
      '/bookings/$orderId/pay',
      body: {},
      useCustomerToken: true,
    );
    final obj = _extractObject(response) ?? const <String, dynamic>{};
    return PayBookingResponse.fromJson(obj);
  }

  // =========================
  // TRANSACTIONS
  // =========================
  Future<List<Transaction>> getTransactions({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final allTransactions = await _getTransactionsFromTransactions();
    var filtered = allTransactions;

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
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
    // 1) coba pakai token normal (admin/kasir)
    try {
      final response = await _apiClient.get(
        '/transactions',
        useCustomerToken: false, // ✅ penting
      );

      final list = _extractList(response);
      final result = <Transaction>[];

      for (final item in list) {
        final m = _asMap(item);
        if (m == null) continue;

        final normalized = Map<String, dynamic>.from(m);
        normalized['transaction_date'] =
            normalized['transaction_date'] ??
            normalized['transactionDate'] ??
            normalized['created_at'] ??
            normalized['createdAt'];

        result.add(Transaction.fromJson(normalized));
      }

      return result;
    } catch (e) {
      // 2) fallback: kalau ternyata endpoint ini memang pakai customer token di backend kamu
      try {
        final response = await _apiClient.get(
          '/transactions',
          useCustomerToken: true,
        );

        final list = _extractList(response);
        final result = <Transaction>[];

        for (final item in list) {
          final m = _asMap(item);
          if (m == null) continue;

          final normalized = Map<String, dynamic>.from(m);
          normalized['transaction_date'] =
              normalized['transaction_date'] ??
              normalized['transactionDate'] ??
              normalized['created_at'] ??
              normalized['createdAt'];

          result.add(Transaction.fromJson(normalized));
        }

        return result;
      } catch (e2) {
        // ✅ jangan return [] biar UI tau ini error beneran
        throw Exception('Gagal load /transactions: $e2 (awal: $e)');
      }
    }
  }

  Future<Transaction> getTransactionById(String id) async {
    // 1) coba dari /transactions list
    try {
      final response = await _apiClient.get(
        '/transactions',
        useCustomerToken: false,
      );
      final list = _extractList(response);

      for (final item in list) {
        final m = _asMap(item);
        if (m == null) continue;

        final oid = m['order_id']?.toString() ?? m['orderId']?.toString();
        final rid = m['id']?.toString();

        if (oid == id || rid == id) {
          final normalized = Map<String, dynamic>.from(m);
          normalized['transaction_date'] =
              normalized['transaction_date'] ??
              normalized['transactionDate'] ??
              normalized['created_at'] ??
              normalized['createdAt'];

          final raw = normalized['transaction_date']?.toString();
          if (raw != null && raw.isNotEmpty) {
            normalized['transaction_date'] = _parseToJakartaTime(
              raw,
            ).toIso8601String();
          }

          return Transaction.fromJson(normalized);
        }
      }
    } catch (_) {
      // ignore
    }

    // 2) fallback dashboard recent
    return _getTransactionFromDashboard(id);
  }

  Future<Transaction> _getTransactionFromDashboard(String id) async {
    // ✅ endpoint sesuai yang kamu kasih
    final response = await _apiClient.get(
      '/dashboard/recent-transactions',
      useCustomerToken: true,
    );
    final list = _extractList(response); // ✅ akan baca data.transactions

    for (final item in list) {
      final m = _asMap(item);
      if (m == null) continue;

      // 1) parse RecentTransaction
      try {
        final recent = RecentTransaction.fromJson(m);

        final orderId = recent.orderId?.toString();
        if (orderId != null && orderId == id) {
          final txDate =
              recent.transactionDate ?? recent.createdAt ?? DateTime.now();

          return Transaction(
            id: orderId,
            orderId: orderId,
            transactionDate: txDate,
            paymentStatus: (recent.status ?? 'unknown').toString(),
            paymentMethod: recent.paymentMethod?.toString(),
            customerPhone: recent.customerPhone?.toString(),
            customerName: recent.customerName?.toString(),
            grandTotal: recent.totalAmount?.toInt(),
            cashierName:
                (recent.cashier?['name'] ?? recent.cashier?['username'])
                    ?.toString(),
          );
        }
      } catch (_) {
        // ignore
      }

      // 2) fallback direct
      final oid = m['order_id']?.toString() ?? m['orderId']?.toString();
      if (oid == id) {
        final normalized = Map<String, dynamic>.from(m);
        normalized['transaction_date'] =
            normalized['transaction_date'] ??
            normalized['transactionDate'] ??
            normalized['created_at'] ??
            normalized['createdAt'];

        return Transaction.fromJson(normalized);
      }
    }

    throw Exception('Transaksi tidak ditemukan');
  }

  // =========================
  // DASHBOARD SUMMARY / REPORT
  // =========================
  /// karena ApiClient kamu tidak ada getSalesReport(), kita pakai GET biasa.
  /// Endpoint yang kamu kasih: /api/v1/dashboard/summary  -> berarti di ApiClient cukup "/dashboard/summary"
  Future<DashboardSummary> getDashboardSummary() async {
    final response = await _apiClient.get(
      '/dashboard/summary',
      useCustomerToken: true,
    );

    final root = _asMap(response);
    if (root == null) throw Exception('Invalid response');

    final data = _asMap(root['data']);
    if (data == null) throw Exception('Invalid dashboard summary data');

    return DashboardSummary.fromJson(data);
  }
}
