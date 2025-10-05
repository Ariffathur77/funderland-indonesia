import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'package:funderland_indonesia/models/sales_event.dart';

class BookingRepository {
  final ApiClient _apiClient;

  BookingRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<BookingResponse> createBooking(BookingData bookingData) async {
    final response = await _apiClient.post(
      '/bookings',
      body: bookingData.toJson(),
    );

    // Debug: Print the raw response
    print('Booking API Response: $response');
    print('Response type: ${response.runtimeType}');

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
        if (response.containsKey(field) && response[field] != null) {
          print('Found redirect URL in field "$field": ${response[field]}');
        }
      }

      // Check for nested payment data
      if (response.containsKey('payment') && response['payment'] is Map) {
        final payment = response['payment'] as Map<String, dynamic>;
        print('Payment data found: $payment');
        for (final field in possibleRedirectFields) {
          if (payment.containsKey(field) && payment[field] != null) {
            print('Found redirect URL in payment.$field: ${payment[field]}');
          }
        }
      }
    }

    // Parse the response using the updated BookingResponse model
    BookingResponse bookingResponse;
    try {
      bookingResponse = BookingResponse.fromJson(response);
      print('Successfully parsed booking response');
    } catch (e) {
      print('Error parsing booking response: $e');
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
          print('Found alternative redirect URL in field "$field": $url');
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
            print('Found redirect URL in payment.$field: $url');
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

    print('Final Booking Response: ${bookingResponse.toJson()}');
    print('Final Redirect URL: ${bookingResponse.redirectUrl}');

    return bookingResponse;
  }

  Future<BookingResponse> getBooking(String orderId) async {
    final response = await _apiClient.get('/bookings/$orderId');
    return BookingResponse.fromJson(response);
  }

  // Sales History methods - using dashboard endpoint with client-side filtering
  // TODO: Switch to dedicated /transactions endpoint when backend implements search/date filtering
  Future<List<SalesEvent>> getSalesEvents({
    String? currentUserName,
    String? currentUserPhone,
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    print(
      'BookingRepository: Calling dashboard endpoint with client-side filtering',
    );
    print('Search: $searchQuery, Start: $startDate, End: $endDate');

    // Get all transactions from dashboard
    final allTransactions = await _getSalesEventsFromDashboard(
      currentUserName: currentUserName,
      currentUserPhone: currentUserPhone,
    );

    // Apply client-side filtering
    List<SalesEvent> filteredTransactions = allTransactions;

    // Filter by search query (cashier name, customer phone, event name)
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filteredTransactions = filteredTransactions.where((tx) {
        final cashierMatch = tx.cashierName.toLowerCase().contains(query);
        final phoneMatch = tx.phoneNumber.toLowerCase().contains(query);
        final eventMatch = tx.event.name.toLowerCase().contains(query);
        return cashierMatch || phoneMatch || eventMatch;
      }).toList();
    }

    // Filter by date range
    if (startDate != null) {
      filteredTransactions = filteredTransactions.where((tx) {
        return tx.bookingDate.isAfter(
          startDate.subtract(const Duration(days: 1)),
        );
      }).toList();
    }

    if (endDate != null) {
      filteredTransactions = filteredTransactions.where((tx) {
        return tx.bookingDate.isBefore(endDate.add(const Duration(days: 1)));
      }).toList();
    }

    print(
      'BookingRepository: Filtered ${allTransactions.length} -> ${filteredTransactions.length} transactions',
    );
    return filteredTransactions;
  }

  // Fallback method using dashboard endpoint
  Future<List<SalesEvent>> _getSalesEventsFromDashboard({
    String? currentUserName,
    String? currentUserPhone,
  }) async {
    print(
      'BookingRepository: Calling /dashboard/recent-transactions (fallback)',
    );
    try {
      final response = await _apiClient.get('/dashboard/recent-transactions');
      print('BookingRepository: Response type: ${response.runtimeType}');
      print('BookingRepository: Response: $response');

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

      print('BookingRepository: Found ${transactionsData.length} transactions');

      // Convert RecentTransaction data to SalesEvent format
      final salesEvents = transactionsData
          .map((json) {
            try {
              final recentTx = RecentTransaction.fromJson(
                json as Map<String, dynamic>,
              );
              // Create a SalesEvent from RecentTransaction data with user info
              return SalesEvent(
                id: recentTx.orderId ?? 'unknown',
                bookingDate: recentTx.createdAt ?? DateTime.now(),
                phoneNumber: currentUserPhone ?? 'N/A',
                ticketQuantity: recentTx.ticketQuantity ?? 1,
                companionQuantity: recentTx.companionQuantity ?? 0,
                paymentMethod: 'N/A', // Not available
                paymentStatus: recentTx.status ?? 'unknown',
                totalAmount: (recentTx.totalAmount ?? 0).toDouble(),
                orderId: recentTx.orderId ?? 'unknown',
                event: EventManagement(
                  id: recentTx.event?.id ?? 0,
                  name: recentTx.event?.name ?? 'Event name not available',
                  description: 'Event details from transaction data',
                  ticketPrice: recentTx.event?.ticketPrice ?? 0,
                  weekendPrice: 0, // Not provided in recent transactions
                  companionTicketPrice:
                      recentTx.event?.companionTicketPrice ?? 0,
                  companionWeekendPrice:
                      0, // Not provided in recent transactions
                  freeCompanion: recentTx.event?.freeCompanion ?? false,
                  startDate: DateTime.now(), // Not provided
                  endDate: DateTime.now(), // Not provided
                  createdAt: DateTime.now(),
                  updatedAt: DateTime.now(),
                  location: EventLocation(
                    id: 0,
                    name: 'Unknown',
                    address: '',
                    latitude: 0.0,
                    longitude: 0.0,
                  ),
                  category: EventCategory(id: 0, name: 'Unknown', code: 'UNK'),
                  devices: [],
                ),
                cashier: currentUserName != null
                    ? User(
                        id: 0,
                        name: currentUserName,
                        username: '',
                        email: '',
                        phone: currentUserPhone ?? '',
                        role: Role(id: 0, name: 'Unknown', permissions: []),
                        isActive: true,
                      )
                    : null,
              );
            } catch (e) {
              print('BookingRepository: Error converting transaction: $e');
              return null;
            }
          })
          .where((e) => e != null)
          .cast<SalesEvent>()
          .toList();

      print(
        'BookingRepository: Successfully converted ${salesEvents.length} sales events',
      );
      return salesEvents;
    } catch (e) {
      print('BookingRepository: Error fetching recent transactions: $e');
      return [];
    }
  }

  Future<SalesEvent> getSalesEventById(
    String id, {
    String? cashierName,
    String? customerPhone,
  }) async {
    print('BookingRepository: Getting sales event by ID: $id');
    print('BookingRepository: Cashier: $cashierName, Phone: $customerPhone');

    // For FN-ORDER transactions, skip /sale-events call and use dashboard data directly
    if (id.startsWith('FN-ORDER')) {
      print(
        'BookingRepository: FN-ORDER transaction detected, using dashboard data directly',
      );
      return await _getSalesEventFromDashboard(
        id,
        cashierName: cashierName,
        customerPhone: customerPhone,
      );
    }

    try {
      // Try to get detailed data from sale-events endpoint first
      final response = await _apiClient.get('/sale-events/$id');
      print('BookingRepository: Found detailed sales event data');
      return SalesEvent.fromJson(response);
    } catch (e) {
      print(
        'BookingRepository: Detailed endpoint failed ($e), falling back to dashboard data',
      );
      return await _getSalesEventFromDashboard(
        id,
        cashierName: cashierName,
        customerPhone: customerPhone,
      );
    }
  }

  Future<SalesEvent> _getSalesEventFromDashboard(
    String id, {
    String? cashierName,
    String? customerPhone,
  }) async {
    try {
      final response = await _apiClient.get('/dashboard/recent-transactions');
      print('BookingRepository: Response type: ${response.runtimeType}');
      print('BookingRepository: Response: $response');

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
        print(
          'BookingRepository: Found matching transaction for order_id: $id',
        );

        // Convert to SalesEvent using the new backend data structure
        return SalesEvent(
          id: recentTx.orderId ?? 'unknown',
          bookingDate: recentTx.createdAt ?? DateTime.now(),
          phoneNumber: customerPhone ?? 'N/A', // Use provided customer phone
          ticketQuantity: recentTx.ticketQuantity ?? 1,
          companionQuantity: recentTx.companionQuantity ?? 0,
          paymentMethod: 'N/A', // Not available
          paymentStatus: recentTx.status ?? 'unknown',
          totalAmount: (recentTx.totalAmount ?? 0).toDouble(),
          orderId: recentTx.orderId ?? 'unknown',
          event: EventManagement(
            id: recentTx.event?.id ?? 0,
            name: recentTx.event?.name ?? 'Event name not available',
            description: 'Event details from transaction data',
            ticketPrice: recentTx.event?.ticketPrice ?? 0,
            weekendPrice: 0, // Not provided in recent transactions
            companionTicketPrice: recentTx.event?.companionTicketPrice ?? 0,
            companionWeekendPrice: 0, // Not provided in recent transactions
            freeCompanion: recentTx.event?.freeCompanion ?? false,
            startDate: DateTime.now(), // Not provided
            endDate: DateTime.now(), // Not provided
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
            location: EventLocation(
              id: 0,
              name: 'Unknown',
              address: '',
              latitude: 0.0,
              longitude: 0.0,
            ),
            category: EventCategory(id: 0, name: 'Unknown', code: 'UNK'),
            devices: [],
          ),
          cashier: cashierName != null
              ? User(
                  id: 0,
                  name: cashierName,
                  username: '',
                  email: '',
                  phone: customerPhone ?? '',
                  role: Role(id: 0, name: 'Unknown', permissions: []),
                  isActive: true,
                )
              : null, // Use provided cashier name
        );
      } else {
        throw Exception('Transaction with order_id $id not found');
      }
    } catch (error) {
      print('BookingRepository: Dashboard lookup failed: $error');
      throw Exception('Unable to load sales detail for ID: $id');
    }
  }
}
