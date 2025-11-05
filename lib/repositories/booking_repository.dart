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

  // Cache for event details to avoid repeated API calls

  // Helper function to parse UTC datetime string to Jakarta timezone
  DateTime _parseToJakartaTime(String? dateTimeString) {
    if (dateTimeString == null || dateTimeString.isEmpty) {
      final jakarta = tz.getLocation('Asia/Jakarta');
      return tz.TZDateTime.now(jakarta);
    }

    try {
      // Parse the datetime string (already in Jakarta timezone from backend)
      final dateTime = DateTime.parse(dateTimeString);
      final jakarta = tz.getLocation('Asia/Jakarta');
      return tz.TZDateTime.from(dateTime, jakarta);
    } catch (e) {
      final jakarta = tz.getLocation('Asia/Jakarta');
      return tz.TZDateTime.now(jakarta);
    }
  }

  // Method to get event details with caching

  Future<BookingResponse> createBooking(BookingData bookingData) async {
    final response = await _apiClient.post(
      '/bookings',
      body: bookingData.toJson(),
    );
    // Check for common Midtrans response patterns
    if (response is Map<String, dynamic>) {
      // Check if there's a payment_url, redirect_url, or similar field
      final possibleRedirectFields = [
        'redirect_url',
        'redirectUrl',
        'payment_url',
        'paymentUrl',
        'url',
      ];
      for (final field in possibleRedirectFields) {
        if (response.containsKey(field) && response[field] != null) {}
      }

      // Check for nested payment data
      if (response.containsKey('payment') && response['payment'] is Map) {
        final payment = response['payment'] as Map<String, dynamic>;
        for (final field in possibleRedirectFields) {
          if (payment.containsKey(field) && payment[field] != null) {}
        }
      }
    }

    // Parse the response using the updated BookingResponse model
    BookingResponse bookingResponse;
    try {
      bookingResponse = BookingResponse.fromJson(response);
    } catch (e) {
      // Create a minimal response if parsing fails
      final data = response['data'] ?? response;
      bookingResponse = BookingResponse(
        id: data['id'] ?? 0,
        orderId: data['order_id'] ?? '',
        eventId: data['event_management_id'] ?? data['event_id'] ?? 0,
        status: response['status'] ?? data['status'] ?? 'unknown',
        createdAt: DateTime.now(),
      );
    }

    // If redirectUrl is null, try to find it in alternative fields
    if (bookingResponse.redirectUrl == null &&
        response is Map<String, dynamic>) {
      final possibleUrlFields = [
        'redirect_url',
        'redirectUrl',
        'payment_url',
        'paymentUrl',
        'url',
        'checkout_url',
        'checkoutUrl',
      ];

      // Check top-level fields
      for (final field in possibleUrlFields) {
        final url = response[field];
        if (url != null && url is String && url.isNotEmpty) {
          bookingResponse = BookingResponse(
            id: bookingResponse.id,
            orderId: bookingResponse.orderId,
            eventId: bookingResponse.eventId,
            status: bookingResponse.status,
            redirectUrl: url,
            createdAt: bookingResponse.createdAt,
            eventManagement: bookingResponse.eventManagement,
            totalAmount: bookingResponse.totalAmount,
          );
          break;
        }
      }

      // Check nested payment object if still no URL found
      if (bookingResponse.redirectUrl == null &&
          response['payment'] is Map<String, dynamic>) {
        final payment = response['payment'] as Map<String, dynamic>;
        for (final field in possibleUrlFields) {
          final url = payment[field];
          if (url != null && url is String && url.isNotEmpty) {
            bookingResponse = BookingResponse(
              id: bookingResponse.id,
              orderId: bookingResponse.orderId,
              eventId: bookingResponse.eventId,
              status: bookingResponse.status,
              redirectUrl: url,
              createdAt: bookingResponse.createdAt,
              eventManagement: bookingResponse.eventManagement,
              totalAmount: bookingResponse.totalAmount,
            );
            break;
          }
        }
      }
    }
    return bookingResponse;
  }

  Future<BookingResponse> getBooking(String orderId) async {
    final response = await _apiClient.get('/bookings/$orderId');
    return BookingResponse.fromJson(response);
  }

  // Sales History methods - using /transactions endpoint as primary
  Future<List<Transaction>> getTransactions({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    // Get all transactions from /transactions endpoint
    final allTransactions = await _getTransactionsFromTransactions();

    // Apply client-side filtering
    List<Transaction> filteredTransactions = allTransactions;

    // Filter by search query (cashier name, customer phone, event name)
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filteredTransactions = filteredTransactions.where((tx) {
        final cashierMatch = (tx.cashierName ?? '').toLowerCase().contains(
          query,
        );
        final phoneMatch = (tx.customerPhone ?? '').toLowerCase().contains(
          query,
        );
        final eventMatch = (tx.eventName).toLowerCase().contains(query);
        return cashierMatch || phoneMatch || eventMatch;
      }).toList();
    }

    // Filter by date range
    if (startDate != null) {
      final startUtc = startDate.toUtc();
      filteredTransactions = filteredTransactions.where((tx) {
        return !tx.transactionDate.isBefore(startUtc);
      }).toList();
    }

    if (endDate != null) {
      final endUtc = endDate.toUtc();
      filteredTransactions = filteredTransactions.where((tx) {
        return !tx.transactionDate.isAfter(endUtc);
      }).toList();
    }

    // For transactions with empty payment method, try to get from detailed endpoint
    for (int i = 0; i < filteredTransactions.length; i++) {
      final tx = filteredTransactions[i];
      if ((tx.paymentMethod ?? '').isEmpty) {
        try {
          final detailedTx = await getTransactionById(tx.id);
          filteredTransactions[i] = Transaction(
            id: tx.id,
            transactionDate: tx.transactionDate,
            grandTotal: tx.grandTotal,
            paymentStatus: tx.paymentStatus,
            createdAt: tx.createdAt,
            updatedAt: tx.updatedAt,
            details: tx.details,
            orderId: tx.orderId,
            cashierName: tx.cashierName,
            customerName: tx.customerName,
            paymentMethod: detailedTx.paymentMethod,
            customerPhone: tx.customerPhone,
          );
          // ignore: empty_catches
        } catch (e) {}
      }
    }
    return filteredTransactions;
  }

  // Primary method using /transactions endpoint
  Future<List<Transaction>> _getTransactionsFromTransactions() async {
    // Use /transactions endpoint as primary
    try {
      final response = await _apiClient.get('/transactions');
      List<dynamic> transactionsData = [];

      if (response is List) {
        transactionsData = response;
      } else if (response is Map<String, dynamic>) {
        if (response.containsKey('data')) {
          final data = response['data'];
          if (data is List) {
            transactionsData = data;
          } else if (data is Map<String, dynamic> &&
              data.containsKey('transactions')) {
            final transactions = data['transactions'];
            if (transactions is List) {
              transactionsData = transactions;
            }
          }
        } else if (response.containsKey('transactions')) {
          final data = response['transactions'];
          if (data is List) {
            transactionsData = data;
          }
        }
      }

      // Convert transaction data directly to Transaction format
      final transactions = <Transaction>[];

      for (final json in transactionsData) {
        try {
          final tx = json as Map<String, dynamic>;
          // Try to get real event details for location information
          Map<String, dynamic>? firstDetail;
          Map<String, dynamic>? saleEvent;
          if (tx['details'] != null && (tx['details'] as List).isNotEmpty) {
            firstDetail = (tx['details'] as List).first as Map<String, dynamic>;
            saleEvent = firstDetail['sale_event'] as Map<String, dynamic>?;
            if (saleEvent != null && saleEvent['id'] != null) {
              try {
                // ignore: empty_catches
              } catch (e) {}
            }
          }

          // Extract ticket quantity and companion quantity from details
          if (tx['details'] != null && (tx['details'] as List).isNotEmpty) {}

          // Extract QR codes from tickets
          List<String> qrCodes = [];
          if (tx['details'] != null && (tx['details'] as List).isNotEmpty) {
            final firstDetail =
                (tx['details'] as List).first as Map<String, dynamic>;
            final tickets = firstDetail['tickets'] as List?;
            if (tickets != null) {
              for (var ticket in tickets) {
                final qrCode = ticket['qr_code']?.toString();
                if (qrCode != null && qrCode.isNotEmpty) {
                  qrCodes.add(qrCode);
                }
              }
            }
          }

          final transaction = Transaction(
            id: tx['order_id'] ?? tx['id'] ?? 'unknown',
            transactionDate: _parseToJakartaTime(
              tx['transaction_date'] ?? tx['created_at'],
            ),
            grandTotal: (tx['grand_total'] ?? tx['total_amount'] ?? 0)
                .toDouble(),
            paymentStatus: tx['payment_status'] ?? tx['status'] ?? 'unknown',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
            details:
                (tx['details'] as List<dynamic>?)
                    ?.map(
                      (d) =>
                          TransactionDetail.fromJson(d as Map<String, dynamic>),
                    )
                    .toList() ??
                [],
            orderId: tx['order_id'] ?? tx['id'] ?? 'unknown',
            cashierName: tx['cashier_name'],
            customerName: tx['customer_name'],
            paymentMethod: tx['payment_method'] ?? '',
            customerPhone: tx['customer_phone'],
          );

          transactions.add(transaction);
          // ignore: empty_catches
        } catch (e) {}
      }

      return transactions;
    } catch (e) {
      return [];
    }
  }

  Future<Transaction> getTransactionById(String id) async {
    try {
      // Use the /transactions endpoint to get transaction details
      final response = await _apiClient.get('/transactions');
      List<dynamic> transactionsData = [];

      if (response is List) {
        transactionsData = response;
      } else if (response is Map<String, dynamic>) {
        if (response.containsKey('data')) {
          final data = response['data'];
          if (data is List) {
            transactionsData = data;
          } else if (data is Map<String, dynamic> &&
              data.containsKey('transactions')) {
            final transactions = data['transactions'];
            if (transactions is List) {
              transactionsData = transactions;
            }
          }
        } else if (response.containsKey('transactions')) {
          final data = response['transactions'];
          if (data is List) {
            transactionsData = data;
          }
        }
      }

      final matchingTransaction = transactionsData.firstWhere(
        (tx) => tx['order_id'] == id || tx['id'] == id,
        orElse: () => null,
      );

      if (matchingTransaction != null) {
        final tx = matchingTransaction as Map<String, dynamic>;

        // Extract details first
        final details = (tx['details'] ?? []) as List;
        final firstDetail = details.isNotEmpty
            ? details.first as Map<String, dynamic>
            : null;
        final saleEvent = firstDetail?['sale_event'] as Map<String, dynamic>?;

        // Try to get real event details for location information
        if (saleEvent != null && saleEvent['id'] != null) {
          try {
            // ignore: empty_catches
          } catch (e) {}
        }

        // Extract ticket quantity and companion quantity from details
        if (tx['details'] != null && (tx['details'] as List).isNotEmpty) {}

        // Extract QR codes from tickets
        List<String> qrCodes = [];
        if (tx['details'] != null && (tx['details'] as List).isNotEmpty) {
          final firstDetail =
              (tx['details'] as List).first as Map<String, dynamic>;
          final tickets = firstDetail['tickets'] as List?;
          if (tickets != null) {
            for (var ticket in tickets) {
              final qrCode = ticket['qr_code']?.toString();
              if (qrCode != null && qrCode.isNotEmpty) {
                qrCodes.add(qrCode);
              }
            }
          }
        }

        return Transaction(
          id: tx['order_id'] ?? tx['id'] ?? 'unknown',
          transactionDate: _parseToJakartaTime(
            tx['transaction_date'] ?? tx['created_at'],
          ),
          grandTotal: (tx['grand_total'] ?? tx['total_amount'] ?? 0).toDouble(),
          paymentStatus: tx['payment_status'] ?? tx['status'] ?? 'unknown',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          details:
              (tx['details'] as List<dynamic>?)
                  ?.map(
                    (d) =>
                        TransactionDetail.fromJson(d as Map<String, dynamic>),
                  )
                  .toList() ??
              [],
          orderId: tx['order_id'] ?? tx['id'] ?? 'unknown',
          cashierName: tx['cashier_name'],
          customerName: tx['customer_name'],
          paymentMethod: tx['payment_method'] ?? '',
          customerPhone: tx['customer_phone'],
        );
      } else {
        throw Exception('Transaction with ID $id not found');
      }
    } catch (e) {
      return await _getTransactionFromDashboard(id);
    }
  }

  Future<Transaction> _getTransactionFromDashboard(String id) async {
    // Get current user information automatically
    await _authRepository.getCurrentUser();
    try {
      final response = await _apiClient.get('/dashboard/recent-transactions');
      List<dynamic> transactionsData = [];

      if (response is List) {
        transactionsData = response;
      } else if (response is Map<String, dynamic>) {
        if (response.containsKey('data')) {
          final data = response['data'];
          if (data is List) {
            transactionsData = data;
          } else if (data is Map<String, dynamic> &&
              data.containsKey('transactions')) {
            final transactions = data['transactions'];
            if (transactions is List) {
              transactionsData = transactions;
            }
          }
        } else if (response.containsKey('transactions')) {
          final data = response['transactions'];
          if (data is List) {
            transactionsData = data;
          }
        }
      }

      // Find the transaction with matching order_id
      final matchingTransaction = transactionsData.firstWhere((json) {
        final recentTx = RecentTransaction.fromJson(
          json as Map<String, dynamic>,
        );
        return recentTx.orderId == id;
      }, orElse: () => null);

      if (matchingTransaction != null) {
        final recentTx = RecentTransaction.fromJson(
          matchingTransaction as Map<String, dynamic>,
        );
        // For superadmin, allow viewing all transactions (booking and POS)
        // Skip the booking transaction check for detail view
        if (recentTx.event?.id != null) {
          try {
            // ignore: empty_catches
          } catch (e) {}
        }

        // Convert to Transaction using the new backend data structure
        return Transaction(
          id: recentTx.orderId ?? 'unknown',
          transactionDate:
              recentTx.transactionDate ?? recentTx.createdAt ?? DateTime.now(),
          grandTotal: (recentTx.totalAmount ?? 0),
          paymentStatus: recentTx.status ?? 'unknown',
          createdAt: recentTx.createdAt ?? DateTime.now(),
          updatedAt: DateTime.now(),
          details:
              (recentTx.details as List<dynamic>?)
                  ?.map(
                    (d) =>
                        TransactionDetail.fromJson(d as Map<String, dynamic>),
                  )
                  .toList() ??
              [],
          orderId: recentTx.orderId ?? 'unknown',
          cashierName: null, // Not available in recent transactions
          customerName: null, // Not available in recent transactions
          paymentMethod: recentTx.paymentMethod ?? '',
          customerPhone: recentTx.customerPhone,
        );
      } else {
        throw Exception('Transaction with order_id $id not found');
      }
    } catch (error) {
      throw Exception('Unable to load sales detail for ID: $id');
    }
  }

  /// Get sales report from backend API
  Future<dynamic> getSalesReport(Map<String, String> queryParameters) async {
    return _apiClient.getSalesReport(queryParameters);
  }
}
