import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'package:funderland_indonesia/models/sales_event.dart';
import 'package:funderland_indonesia/repositories/auth_repository.dart';

class BookingRepository {
  final ApiClient _apiClient;
  final AuthRepository _authRepository;

  BookingRepository({
    required ApiClient apiClient,
    required AuthRepository authRepository,
  }) : _apiClient = apiClient,
       _authRepository = authRepository;

  // Cache for event details to avoid repeated API calls
  final Map<int, EventManagement> _eventCache = {};

  // Method to get event details with caching
  Future<EventManagement?> _getEventDetails(int eventId) async {
    if (_eventCache.containsKey(eventId)) {
      return _eventCache[eventId];
    }

    try {
      final response = await _apiClient.get('/events/$eventId');
      final event = EventManagement.fromJson(response);
      _eventCache[eventId] = event;
      return event;
    } catch (e) {
      print(
        'BookingRepository: Error fetching event details for ID $eventId: $e',
      );
      return null;
    }
  }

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
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    print(
      'BookingRepository: Calling dashboard endpoint with client-side filtering',
    );
    print('Search: $searchQuery, Start: $startDate, End: $endDate');

    // Get all transactions from dashboard
    final allTransactions = await _getSalesEventsFromDashboard();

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
      final startUtc = startDate.toUtc();
      filteredTransactions = filteredTransactions.where((tx) {
        return !tx.bookingDate.isBefore(startUtc);
      }).toList();
    }

    if (endDate != null) {
      final endUtc = endDate.toUtc();
      filteredTransactions = filteredTransactions.where((tx) {
        return !tx.bookingDate.isAfter(endUtc);
      }).toList();
    }

    // For transactions with empty payment method, try to get from detailed endpoint
    for (int i = 0; i < filteredTransactions.length; i++) {
      final tx = filteredTransactions[i];
      if (tx.paymentMethod.isEmpty) {
        try {
          final detailedTx = await getSalesEventById(tx.id);
          filteredTransactions[i] = SalesEvent(
            id: tx.id,
            bookingDate: tx.bookingDate,
            phoneNumber: tx.phoneNumber,
            ticketQuantity: tx.ticketQuantity,
            companionQuantity: tx.companionQuantity,
            paymentMethod: detailedTx.paymentMethod,
            paymentStatus: tx.paymentStatus,
            totalAmount: tx.totalAmount,
            orderId: tx.orderId,
            event: tx.event,
            cashier: tx.cashier,
          );
        } catch (e) {
          print(
            'BookingRepository: Failed to get payment method for ${tx.id}: $e',
          );
        }
      }
    }

    print(
      'BookingRepository: Filtered ${allTransactions.length} -> ${filteredTransactions.length} transactions',
    );
    return filteredTransactions;
  }

  // Primary method using dashboard endpoint (working), fallback to transactions
  Future<List<SalesEvent>> _getSalesEventsFromDashboard() async {
    print(
      'BookingRepository: Using /dashboard/recent-transactions (primary working endpoint)',
    );

    // Get current user information automatically
    final currentUser = await _authRepository.getCurrentUser();
    final currentUserName = currentUser?.name;
    final currentUserPhone = currentUser?.phone;

    print(
      'BookingRepository: Current user - Name: $currentUserName, Phone: $currentUserPhone',
    );

    // Use dashboard endpoint as primary since it works (200 OK)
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
      final salesEvents = <SalesEvent>[];

      for (final json in transactionsData) {
        try {
          final recentTx = RecentTransaction.fromJson(
            json as Map<String, dynamic>,
          );

          // Try to get real event details for location information
          EventManagement? realEvent;
          if (recentTx.event?.id != null) {
            realEvent = await _getEventDetails(recentTx.event!.id!);
          }

          // Create a SalesEvent from RecentTransaction data with user info
          final paymentMethod = recentTx.paymentMethod ?? '';
          final paymentStatus = recentTx.status ?? 'unknown';
          final inferredPaymentMethod = paymentMethod.isNotEmpty
              ? paymentMethod
              : (paymentStatus == 'paid' ? 'Midtrans' : '');

          final salesEvent = SalesEvent(
            id: recentTx.orderId ?? 'unknown',
            bookingDate: recentTx.createdAt ?? DateTime.now(),
            phoneNumber: currentUserPhone ?? 'N/A',
            ticketQuantity: recentTx.ticketQuantity ?? 1,
            companionQuantity: recentTx.companionQuantity ?? 0,
            paymentMethod: inferredPaymentMethod,
            paymentStatus: paymentStatus,
            totalAmount: (recentTx.totalAmount ?? 0).toDouble(),
            orderId: recentTx.orderId ?? 'unknown',
            event:
                realEvent ??
                EventManagement(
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
                    name: recentTx.location ?? 'Unknown',
                    address: '',
                    latitude: 0.0,
                    longitude: 0.0,
                  ),
                  category: EventCategory(id: 0, name: 'Unknown', code: 'UNK'),
                  devices: [],
                ),
            cashier: recentTx.cashier != null
                ? User.fromJson(recentTx.cashier!)
                : (currentUserName != null
                      ? User(
                          id: 0,
                          name: currentUserName,
                          username: '',
                          email: '',
                          phone: currentUserPhone ?? '',
                          role: Role(id: 0, name: 'Unknown', permissions: []),
                          isActive: true,
                        )
                      : null),
          );

          salesEvents.add(salesEvent);
        } catch (e) {
          print('BookingRepository: Error converting transaction: $e');
        }
      }

      print(
        'BookingRepository: Successfully converted ${salesEvents.length} sales events',
      );
      return salesEvents;
    } catch (e) {
      print('BookingRepository: Dashboard endpoint failed: $e');

      // Try transactions endpoint as last resort (even though it gives 403)
      print('BookingRepository: Trying /transactions as last resort');
      try {
        final response = await _apiClient.get('/transactions');
        print('BookingRepository: /transactions worked unexpectedly!');

        // Parse transactions response if it somehow works
        List<dynamic> transactionsData = [];
        if (response is Map<String, dynamic> && response.containsKey('data')) {
          final data = response['data'];
          if (data is List) {
            transactionsData = data;
          }
        }

        if (transactionsData.isNotEmpty) {
          final salesEvents = transactionsData
              .map((json) {
                try {
                  final tx = json as Map<String, dynamic>;
                  return SalesEvent(
                    id: tx['order_id'] ?? 'unknown',
                    bookingDate: DateTime.parse(
                      tx['created_at'] ?? DateTime.now().toIso8601String(),
                    ),
                    phoneNumber: currentUserPhone ?? 'N/A',
                    ticketQuantity: tx['ticket_quantity'] ?? 1,
                    companionQuantity: tx['companion_quantity'] ?? 0,
                    paymentMethod: tx['payment_method'] ?? '',
                    paymentStatus: tx['status'] ?? 'unknown',
                    totalAmount: (tx['total_amount'] ?? 0).toDouble(),
                    orderId: tx['order_id'] ?? 'unknown',
                    event: EventManagement(
                      id: tx['event']?['id'] ?? 0,
                      name: tx['event']?['name'] ?? 'Event name not available',
                      description: 'Event details from transaction data',
                      ticketPrice: tx['event']?['ticket_price'] ?? 0,
                      weekendPrice: 0,
                      companionTicketPrice:
                          tx['event']?['companion_ticket_price'] ?? 0,
                      companionWeekendPrice: 0,
                      freeCompanion: tx['event']?['free_companion'] ?? false,
                      startDate: DateTime.now(),
                      endDate: DateTime.now(),
                      createdAt: DateTime.now(),
                      updatedAt: DateTime.now(),
                      location: EventLocation(
                        id: 0,
                        name: tx['location'] ?? 'Unknown',
                        address: '',
                        latitude: 0.0,
                        longitude: 0.0,
                      ),
                      category: EventCategory(
                        id: 0,
                        name: 'Unknown',
                        code: 'UNK',
                      ),
                      devices: [],
                    ),
                    cashier: tx['cashier'] != null
                        ? User.fromJson(tx['cashier'] as Map<String, dynamic>)
                        : (currentUserName != null
                              ? User(
                                  id: 0,
                                  name: currentUserName,
                                  username: '',
                                  email: '',
                                  phone: currentUserPhone ?? '',
                                  role: Role(
                                    id: 0,
                                    name: 'Unknown',
                                    permissions: [],
                                  ),
                                  isActive: true,
                                )
                              : null),
                  );
                } catch (e) {
                  print('BookingRepository: Error converting transaction: $e');
                  return null;
                }
              })
              .where((e) => e != null)
              .cast<SalesEvent>()
              .toList();

          return salesEvents;
        }
      } catch (fallbackError) {
        print(
          'BookingRepository: Transactions endpoint also failed: $fallbackError',
        );
      }

      return [];
    }
  }

  Future<SalesEvent> getSalesEventById(String id) async {
    print('BookingRepository: Getting sales event by ID: $id');

    // For FN-ORDER transactions, skip /sale-events call and use dashboard data directly
    if (id.startsWith('FN-ORDER')) {
      print(
        'BookingRepository: FN-ORDER transaction detected, using dashboard data directly',
      );
      return await _getSalesEventFromDashboard(id);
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
      return await _getSalesEventFromDashboard(id);
    }
  }

  Future<SalesEvent> _getSalesEventFromDashboard(String id) async {
    // Get current user information automatically
    final currentUser = await _authRepository.getCurrentUser();
    final currentUserName = currentUser?.name;
    final currentUserPhone = currentUser?.phone;

    print(
      'BookingRepository: Current user - Name: $currentUserName, Phone: $currentUserPhone',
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

        // Try to get real event details for location information
        EventManagement? realEvent;
        if (recentTx.event?.id != null) {
          realEvent = await _getEventDetails(recentTx.event!.id!);
        }

        // Convert to SalesEvent using the new backend data structure
        return SalesEvent(
          id: recentTx.orderId ?? 'unknown',
          bookingDate: recentTx.createdAt ?? DateTime.now(),
          phoneNumber: currentUserPhone ?? 'N/A', // Use current user phone
          ticketQuantity: recentTx.ticketQuantity ?? 1,
          companionQuantity: recentTx.companionQuantity ?? 0,
          paymentMethod: recentTx.paymentMethod ?? '',
          paymentStatus: recentTx.status ?? 'unknown',
          totalAmount: (recentTx.totalAmount ?? 0).toDouble(),
          orderId: recentTx.orderId ?? 'unknown',
          event:
              realEvent ??
              EventManagement(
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
                  name: recentTx.location ?? 'Unknown',
                  address: '',
                  latitude: 0.0,
                  longitude: 0.0,
                ),
                category: EventCategory(id: 0, name: 'Unknown', code: 'UNK'),
                devices: [],
              ),
          cashier: recentTx.cashier != null
              ? User.fromJson(recentTx.cashier!)
              : (currentUserName != null
                    ? User(
                        id: 0,
                        name: currentUserName,
                        username: '',
                        email: '',
                        phone: currentUserPhone ?? '',
                        role: Role(id: 0, name: 'Unknown', permissions: []),
                        isActive: true,
                      )
                    : null), // Use current user name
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
