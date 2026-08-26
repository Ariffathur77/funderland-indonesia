import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/models/event_add_on.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'dart:convert';

class PaidTransactionsPage {
  final List<Transaction> transactions;
  final int totalFromServer;
  final String? nextCursor;
  final bool hasMore;

  PaidTransactionsPage({
    required this.transactions,
    required this.totalFromServer,
    this.nextCursor,
    this.hasMore = false,
  });
}

class BookingRepository {
  final ApiClient _apiClient;

  BookingRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  Map<String, dynamic>? _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return null;
  }

  List<dynamic> _extractList(dynamic response) {
    if (response is List) return response;

    final root = _asMap(response);
    if (root == null) return const [];

    final data = root['data'];

    if (data is List) return data;

    final dataMap = _asMap(data);
    if (dataMap != null) {
      final inner = dataMap['data'];
      if (inner is List) return inner;

      final items = dataMap['items'];
      if (items is List) return items;

      final tx = dataMap['transactions'];
      if (tx is List) return tx;

      final recent = dataMap['recent_transactions'];
      if (recent is List) return recent;

      final recent2 = dataMap['recentTransactions'];
      if (recent2 is List) return recent2;
    }

    if (root['transactions'] is List) return root['transactions'] as List;

    if (root['recent_transactions'] is List) {
      return root['recent_transactions'] as List;
    }

    if (root['recentTransactions'] is List) {
      return root['recentTransactions'] as List;
    }

    return const [];
  }

  Map<String, dynamic>? _extractObject(dynamic response) {
    final root = _asMap(response);
    if (root == null) return null;

    final data = root['data'];
    final dataMap = _asMap(data);
    if (dataMap != null) return dataMap;

    if (root.containsKey('id') || root.containsKey('order_id')) return root;

    return root;
  }

  String _extractErrorMessage(dynamic e) {
    String fallback = e.toString();

    if (e is Map) {
      final m = _asMap(e);
      final msg = m?['message']?.toString();
      if (msg != null && msg.trim().isNotEmpty) return msg.trim();
      final err = m?['error']?.toString();
      if (err != null && err.trim().isNotEmpty) return err.trim();
      return fallback;
    }

    try {
      // ignore: invalid_use_of_protected_member
      final resp = (e as dynamic).response;
      final data = resp?.data;
      final m = _asMap(data);
      final msg = m?['message']?.toString();
      if (msg != null && msg.trim().isNotEmpty) return msg.trim();
    } catch (_) {}

    fallback = fallback.replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
    return fallback;
  }

  // =========================
  // BOOKING
  // =========================
  Future<void> printBookingTickets(String orderId) async {
    final oid = orderId.trim();
    if (oid.isEmpty) throw Exception('Order ID kosong');

    dynamic response;
    try {
      response = await _apiClient.post(
        '/bookings/$oid/print',
        body: const {},
        useCustomerToken: false,
      );
    } catch (e) {
      throw Exception(_extractErrorMessage(e));
    }

    final root = _asMap(response);
    if (root == null) return;

    final success = (root['success'] == true) || (root['ok'] == true);
    final status = (root['status']?.toString() ?? '').toLowerCase().trim();
    final isStatusOk = status.isEmpty || status == 'success' || status == 'ok';

    if (!success && !isStatusOk) {
      final msg = root['message']?.toString().trim();
      throw Exception(msg?.isNotEmpty == true ? msg : 'Print gagal');
    }
  }

  Future<BookingResponse> createBooking(BookingData bookingData) async {
    dynamic response;

    // ✅ pakai normalisasi dari model (biar konsisten)
    final pmNorm = (bookingData.toJson()['payment_method'] ?? '')
        .toString()
        .trim()
        .toUpperCase();

    // ✅ customer token hanya untuk MIDTRANS
    final bool useCustomerToken =
        pmNorm == 'MIDTRANS' || pmNorm.contains('MIDTRANS');

    try {
      response = await _apiClient.post(
        '/bookings',
        body: bookingData.toJson(),
        useCustomerToken: useCustomerToken,
      );
    } catch (e) {
      throw Exception(_extractErrorMessage(e));
    }

    // ✅ SELALU parse via model
    BookingResponse bookingResponse;
    try {
      bookingResponse = BookingResponse.fromJson(response);
    } catch (_) {
      final obj = _extractObject(response);
      if (obj == null) throw Exception('Invalid response from server');
      bookingResponse = BookingResponse.fromJson({
        'status': 'success',
        'message': '',
        'data': obj,
      });
    }

    // ✅ FIX UTAMA:
    // kalau redirect_url ada di response tapi model belum nangkep (varian key),
    // kita merge pakai toJson + fromJson (JANGAN manual constructor)
    final root = _asMap(response);
    if (root != null) {
      final dataMap = _asMap(root['data']);
      final found = (dataMap?['redirect_url'] ?? dataMap?['redirectUrl'])
          ?.toString();

      final hasRedirectInModel = (bookingResponse.redirectUrl ?? '')
          .toString()
          .trim()
          .isNotEmpty;

      if (!hasRedirectInModel && found != null && found.trim().isNotEmpty) {
        final merged = bookingResponse.toJson();
        merged['redirect_url'] = found.trim();
        bookingResponse = BookingResponse.fromJson(merged);
      }
    }

    return bookingResponse;
  }

  Future<BookingResponse> getBooking(String orderId) async {
    dynamic response;

    try {
      response = await _apiClient.get(
        '/bookings/$orderId',
        useCustomerToken: false,
      );
    } catch (_) {
      response = await _apiClient.get(
        '/bookings/$orderId',
        useCustomerToken: true,
      );
    }

    final obj = _extractObject(response);
    if (obj != null && (obj.containsKey('id') || obj.containsKey('order_id'))) {
      return BookingResponse.fromJson({
        'status': 'success',
        'message': '',
        'data': obj,
      });
    }

    return BookingResponse.fromJson(response);
  }

  Future<PayBookingResponse> payBooking(String orderId) async {
    dynamic response;
    try {
      response = await _apiClient.post(
        '/bookings/$orderId/pay',
        body: {},
        useCustomerToken: true,
      );
    } catch (e) {
      throw Exception(_extractErrorMessage(e));
    }

    final obj = _extractObject(response) ?? const <String, dynamic>{};
    return PayBookingResponse.fromJson(obj);
  }

  // =========================
  // CASH TRANSACTIONS
  // =========================
  Future<Map<String, dynamic>> createCashTransactionSimple(
    Map<String, dynamic> payload,
  ) async {
    dynamic response;
    try {
      response = await _apiClient.post(
        '/transactions/cash',
        body: payload,
        useCustomerToken: false,
      );
    } catch (e) {
      throw Exception(_extractErrorMessage(e));
    }

    final obj = _extractObject(response);
    if (obj == null) throw Exception('Invalid response from server');
    return obj;
  }

  Future<Map<String, dynamic>> createCashTransactionV2({
    required int eventId,
    required int ticketQty,
    required int companionQty,
    required int cashReceived,
    required bool sendWhatsapp,
    List<Map<String, dynamic>> addOnSelections = const [],
    String? customerPhone,
  }) async {
    final payload = <String, dynamic>{
      'event_id': eventId,
      'ticket_qty': ticketQty,
      'companion_qty': companionQty,
      'cash_received': cashReceived,
      'add_on_selections': addOnSelections,
      'send_whatsapp': sendWhatsapp,
    };

    if (customerPhone != null && customerPhone.trim().isNotEmpty) {
      payload['customer_phone'] = customerPhone.trim();
    }

    return await createCashTransactionSimple(payload);
  }

  Future<List<EventAddOn>> getEventAddOns(int eventId) async {
    final response = await _apiClient.get(
      '/events/$eventId/add-ons',
      useCustomerToken: false,
    );

    final list = _extractList(response);
    if (list.isEmpty) return const [];

    final out = <EventAddOn>[];
    for (final item in list) {
      final m = _asMap(item);
      if (m == null) continue;
      try {
        out.add(EventAddOn.fromJson(m));
      } catch (_) {}
    }
    return out.where((a) => a.isActive).toList();
  }

  /// ✅ Create CASH transaction with details array
  /// Endpoint: POST /transactions/cash
  Future<BookingResponse> payCash({
    required List<Map<String, dynamic>> details,
    required int cashReceived,
    required String customerPhone,
    required bool sendWhatsapp,
  }) async {
    dynamic response;
    try {
      response = await _apiClient.post(
        '/transactions/cash',
        body: {
          'details': details,
          'cash_received': cashReceived,
          'customer_phone': customerPhone,
          'send_whatsapp': sendWhatsapp,
        },
        useCustomerToken: false,
      );
    } catch (e) {
      throw Exception(_extractErrorMessage(e));
    }

    final obj = _extractObject(response);
    if (obj != null) {
      return BookingResponse.fromJson({
        'status': 'success',
        'message': '',
        'data': obj,
      });
    }

    return BookingResponse.fromJson(response);
  }

  /// ✅ Create CASH transaction with BookingData (legacy)
  /// Endpoint: POST /transactions/cash
  Future<BookingResponse> createCashTransaction(BookingData data) async {
    dynamic response;
    try {
      response = await _apiClient.post(
        '/transactions/cash',
        body: data.toJson(),
        useCustomerToken: false,
      );
    } catch (e) {
      throw Exception(_extractErrorMessage(e));
    }

    final obj = _extractObject(response);
    if (obj != null) {
      return BookingResponse.fromJson({
        'status': 'success',
        'message': '',
        'data': obj,
      });
    }

    return BookingResponse.fromJson(response);
  }

  // =========================
  // TRANSACTIONS
  // =========================
  Future<List<Transaction>> getTransactionsList({
    String? searchQuery,
    String? mode,
    int? locationId,
    int limit = 50,
  }) async {
    try {
      final qp = <String, String>{
        'limit': limit.toString(),
        if (mode != null && mode.trim().isNotEmpty) 'mode': mode.trim(),
        if (locationId != null) 'location_id': locationId.toString(),
        if (searchQuery != null && searchQuery.trim().isNotEmpty)
          'q': searchQuery.trim(),
      };

      final response = await _apiClient.get(
        '/transactions/',
        useCustomerToken: false,
        queryParameters: qp,
      );

      final list = _extractList(response);
      if (list.isEmpty) return const [];

      final result = <Transaction>[];
      for (final item in list) {
        final m = _asMap(item);
        if (m == null) continue;

        final normalized = Map<String, dynamic>.from(m);
        normalized['details'] = normalized['details'] ?? [];

        if (normalized['event_name'] == null &&
            normalized['eventName'] == null) {
          normalized['event_name'] = normalized['sale_event_name'];
        }
        if (normalized['event_location_name'] == null &&
            normalized['eventLocationName'] == null) {
          normalized['event_location_name'] = normalized['location_name'];
        }
        if (normalized['event_location_address'] == null &&
            normalized['eventLocationAddress'] == null) {
          normalized['event_location_address'] = normalized['location_address'];
        }

        // ✅ Extract location from nested details[0].sale_event.location
        if (normalized['details'] != null &&
            normalized['details'] is List &&
            (normalized['details'] as List).isNotEmpty) {
          final firstDetail = normalized['details'][0];
          if (firstDetail is Map<String, dynamic>) {
            final saleEvent =
                firstDetail['sale_event'] ?? firstDetail['saleEvent'];
            if (saleEvent is Map<String, dynamic>) {
              // Get location object from sale_event
              final loc = saleEvent['location'];
              if (loc is Map<String, dynamic>) {
                // Extract location name
                if ((normalized['location_name'] == null ||
                        normalized['location_name'].toString().isEmpty) &&
                    (loc['name'] ?? '').toString().isNotEmpty) {
                  normalized['location_name'] = loc['name'];
                }
                // Also set event_location_name for Transaction model
                if ((normalized['event_location_name'] == null ||
                        normalized['event_location_name'].toString().isEmpty) &&
                    (loc['name'] ?? '').toString().isNotEmpty) {
                  normalized['event_location_name'] = loc['name'];
                }
                // Extract location address
                if ((normalized['location_address'] == null ||
                        normalized['location_address'].toString().isEmpty) &&
                    (loc['address'] ?? '').toString().isNotEmpty) {
                  normalized['location_address'] = loc['address'];
                }
                // Also set event_location_address for Transaction model
                if ((normalized['event_location_address'] == null ||
                        normalized['event_location_address']
                            .toString()
                            .isEmpty) &&
                    (loc['address'] ?? '').toString().isNotEmpty) {
                  normalized['event_location_address'] = loc['address'];
                }
                // Extract location_id
                if ((normalized['location_id'] == null) && loc['id'] != null) {
                  normalized['location_id'] = loc['id'];
                }
              }
              // Also get from sale_event.location_name and sale_event.location_id directly
              if ((normalized['location_name'] == null ||
                      normalized['location_name'].toString().isEmpty) &&
                  (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                normalized['location_name'] = saleEvent['location_name'];
              }
              if ((normalized['event_location_name'] == null ||
                      normalized['event_location_name'].toString().isEmpty) &&
                  (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                normalized['event_location_name'] = saleEvent['location_name'];
              }
              if ((normalized['location_id'] == null) &&
                  saleEvent['location_id'] != null) {
                normalized['location_id'] = saleEvent['location_id'];
              }
            }
          }
        }

        result.add(Transaction.fromJson(normalized));
      }

      return result;
    } catch (e) {
      throw Exception('Gagal memuat transaksi: $e');
    }
  }

  Future<List<Transaction>> getTransactions({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final allTransactions = await getTransactionsList(
      searchQuery: searchQuery,
      mode: 'checkin',
      limit: 1000,
    );

    var filtered = allTransactions;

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

  Future<List<Transaction>> getAllPaidTransactionsWithPagination({
    String? searchQuery,
    int? locationId,
    int maxTotal = 20000, // safety cap, bukan target
    int pageSize = 500,
    String? startDate,
    String? endDate,
    String? startTime,
    String? endTime,
    int? userId,
  }) async {
    final allTransactions = <Transaction>[];
    String? cursor;
    int serverTotal = 0;
    int safetyLoopGuard = 0;
    // batas jumlah iterasi maksimum, jaga-jaga kalau backend gak pernah
    // ngirim next_cursor null (mencegah infinite loop)
    final int maxIterations = (maxTotal / pageSize).ceil() + 5;

    while (true) {
      safetyLoopGuard++;
      if (safetyLoopGuard > maxIterations) break;

      final page = await getPaidTransactionsPage(
        searchQuery: searchQuery,
        locationId: locationId,
        limit: pageSize,
        startDate: startDate,
        endDate: endDate,
        startTime: startTime,
        endTime: endTime,
        userId: userId,
        cursor: cursor,
      );

      if (page.transactions.isEmpty) break;

      allTransactions.addAll(page.transactions);

      // total cuma valid di request pertama (tanpa cursor);
      // request lanjutan bisa balikin total=0/null, jangan overwrite
      if (cursor == null && page.totalFromServer > 0) {
        serverTotal = page.totalFromServer;
      }

      // Berhenti kalau: gak ada next_cursor, ATAU backend bilang has_more=false,
      // ATAU sudah capai maxTotal, ATAU sudah capai serverTotal yang diketahui
      final bool noMoreCursor =
          page.nextCursor == null || page.nextCursor!.isEmpty;
      final bool serverSaysNoMore = page.hasMore == false;
      final bool reachedMaxTotal = allTransactions.length >= maxTotal;
      final bool reachedServerTotal =
          serverTotal > 0 && allTransactions.length >= serverTotal;

      if (noMoreCursor ||
          serverSaysNoMore ||
          reachedMaxTotal ||
          reachedServerTotal) {
        break;
      }

      cursor = page.nextCursor;
    }

    if (allTransactions.length > maxTotal) {
      return allTransactions.sublist(0, maxTotal);
    }

    return allTransactions;
  }

  /// ✅ Versi cursor-based: sesuai desain backend (backend TIDAK baca parameter `page`)
  Future<PaidTransactionsPage> getPaidTransactionsPage({
    String? searchQuery,
    int? locationId,
    int limit = 500,
    String? startDate,
    String? endDate,
    String? startTime,
    String? endTime,
    int? userId,
    String? cursor, // ✅ ganti dari `page` ke `cursor`
  }) async {
    try {
      final qp = <String, String>{
        'limit': limit.toString(),
        if (locationId != null) 'location_id': locationId.toString(),
        if (searchQuery != null && searchQuery.trim().isNotEmpty)
          'search': searchQuery.trim(),
        if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
        if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
        if (startTime != null && startTime.isNotEmpty) 'start_time': startTime,
        if (endTime != null && endTime.isNotEmpty) 'end_time': endTime,
        if (userId != null) 'user_id': userId.toString(),
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor, // ✅
      };

      final response = await _apiClient.get(
        '/reports/transactions',
        useCustomerToken: false,
        queryParameters: qp,
      );

      final root = _asMap(response);
      if (root == null) {
        return PaidTransactionsPage(transactions: const [], totalFromServer: 0);
      }

      List<dynamic> list = [];
      int totalCount = 0;
      String? nextCursor;
      bool hasMore = false;

      final responseData = root['data'];
      if (responseData is Map) {
        final dataMap = Map<String, dynamic>.from(responseData);
        final nestedData = dataMap['data'];

        Map<String, dynamic>? paginationMap;

        if (nestedData is Map) {
          final reportData = (nestedData)['report'];
          if (reportData is List) list = reportData;

          final pagination = (nestedData)['pagination'];
          if (pagination is Map) {
            paginationMap = Map<String, dynamic>.from(pagination);
          }
        }

        if (list.isEmpty) {
          final reportData = dataMap['report'];
          if (reportData is List) list = reportData;
        }

        if (paginationMap == null) {
          final pagination = dataMap['pagination'];
          if (pagination is Map) {
            paginationMap = Map<String, dynamic>.from(pagination);
          }
        }

        if (paginationMap != null) {
          final t = paginationMap['total'];
          if (t != null) {
            totalCount = (t is int) ? t : (int.tryParse(t.toString()) ?? 0);
          }

          final nc = paginationMap['next_cursor'];
          if (nc != null && nc.toString().trim().isNotEmpty) {
            nextCursor = nc.toString();
          }

          hasMore = paginationMap['has_more'] == true;
        }
      }

      if (list.isEmpty) list = _extractList(response);
      if (totalCount == 0) totalCount = list.length;

      if (list.isEmpty) {
        return PaidTransactionsPage(
          transactions: const [],
          totalFromServer: totalCount,
          nextCursor: nextCursor,
          hasMore: hasMore,
        );
      }

      final result = <Transaction>[];
      for (final item in list) {
        final m = _asMap(item);
        if (m == null) continue;
        result.add(Transaction.fromJson(_normalizePaidTransactionItem(m)));
      }

      return PaidTransactionsPage(
        transactions: result,
        totalFromServer: totalCount,
        nextCursor: nextCursor,
        hasMore: hasMore,
      );
    } catch (e) {
      throw Exception('Gagal memuat transaksi: $e');
    }
  }

  /// Backward-compatible wrapper (kalau ada pemanggil lama yang butuh List saja)
  Future<List<Transaction>> getPaidTransactions({
    String? searchQuery,
    int? locationId,
    int limit = 500,
    String? startDate,
    String? endDate,
    String? startTime,
    String? endTime,
    int? userId,
    String? cursor,
  }) async {
    final p = await getPaidTransactionsPage(
      searchQuery: searchQuery,
      locationId: locationId,
      limit: limit,
      startDate: startDate,
      endDate: endDate,
      startTime: startTime,
      endTime: endTime,
      userId: userId,
      cursor: cursor,
    );
    return p.transactions;
  }

  /// Normalisasi 1 item hasil /reports/transactions ke format yang dipahami Transaction.fromJson
  Map<String, dynamic> _normalizePaidTransactionItem(Map<String, dynamic> m) {
    final normalized = Map<String, dynamic>.from(m);

    final dateStr = m['date'] as String? ?? '';
    final timeStr = m['time'] as String? ?? '00:00:00';
    if (dateStr.isNotEmpty) {
      try {
        final dtStr = '${dateStr}T$timeStr';
        normalized['transactionDate'] = DateTime.parse(dtStr).toIso8601String();
      } catch (_) {
        normalized['transactionDate'] = DateTime.now().toIso8601String();
      }
    }

    if (m.containsKey('cashier_name')) {
      normalized['cashierDisplay'] = m['cashier_name'] ?? '-';
    }
    if (m.containsKey('grand_total')) {
      normalized['grandTotal'] = m['grand_total'] ?? 0;
    }
    if (m.containsKey('ticket_quantity')) {
      normalized['qty'] = m['ticket_quantity'] ?? 0;
    }
    if (m.containsKey('companion_quantity')) {
      normalized['companionQty'] = m['companion_quantity'] ?? 0;
    }
    if (m.containsKey('payment_method')) {
      normalized['paymentMethod'] = m['payment_method'] ?? '';
    }
    if (m.containsKey('payment_status')) {
      normalized['paymentStatus'] = m['payment_status'] ?? '';
    }
    if (m.containsKey('order_id')) {
      normalized['orderId'] = m['order_id'] ?? '';
    }
    if (m.containsKey('location_name')) {
      normalized['lokasiName'] = m['location_name'] ?? '-';
    }
    if (m.containsKey('transaction_type')) {
      normalized['transactionType'] = m['transaction_type'] ?? 'booking';
    }
    if (m.containsKey('created_at')) {
      normalized['createdAt'] = m['created_at'];
    }

    if (m.containsKey('scanned_count')) {
      final scannedCount = m['scanned_count'] ?? 0;
      normalized['usedTicketCount'] = scannedCount;
      normalized['usedQty'] = scannedCount;
      normalized['used_qty'] = scannedCount;
    } else {
      normalized['usedTicketCount'] = 0;
      normalized['usedQty'] = 0;
      normalized['used_qty'] = 0;
    }

    int addOnsTotal = 0;
    if (m.containsKey('add_ons') && m['add_ons'] != null) {
      final addOnsValue = m['add_ons'];
      List<dynamic>? parsedList;

      if (addOnsValue is String && addOnsValue.trim().isNotEmpty) {
        try {
          final parsed = jsonDecode(addOnsValue);
          if (parsed is List) parsedList = parsed;
        } catch (_) {}
      } else if (addOnsValue is List) {
        parsedList = addOnsValue;
      }

      if (parsedList != null) {
        for (final item in parsedList) {
          if (item is Map) {
            final total = item['total'];
            if (total != null) {
              addOnsTotal += (total is int)
                  ? total
                  : int.tryParse(total.toString()) ?? 0;
            }
          }
        }
      }
    }
    normalized['addOnsTotalFromApi'] = addOnsTotal;

    normalized['details'] = normalized['details'] ?? [];
    if (normalized['event_name'] == null && normalized['eventName'] == null) {
      normalized['event_name'] = normalized['sale_event_name'] ?? '-';
    }

    return normalized;
  }

  Future<List<Transaction>> getCheckinTransactions({
    String? searchQuery,
    int? locationId,
    int limit = 400,
  }) async {
    return getTransactionsList(
      searchQuery: searchQuery,
      mode: 'checkin',
      locationId: locationId,
      limit: limit,
    );
  }

  Future<List<Transaction>> getAllTransactions({
    String? searchQuery,
    int? locationId,
    int limit = 400,
  }) async {
    return getTransactionsList(
      searchQuery: searchQuery,
      mode: null,
      locationId: locationId,
      limit: limit,
    );
  }

  Future<Map<String, dynamic>> getTransactionsPaginated({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    int page = 1,
    int pageSize = 20,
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

    filtered.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

    final totalCount = filtered.length;
    final totalPages = (totalCount / pageSize).ceil();
    final hasMore = page < totalPages;
    final currentPage = page.clamp(1, totalPages > 0 ? totalPages : 1);

    final startIndex = (currentPage - 1) * pageSize;
    final endIndex = startIndex + pageSize;
    final pagedTransactions = filtered.sublist(
      startIndex,
      endIndex.clamp(0, totalCount),
    );

    return {
      'transactions': pagedTransactions,
      'currentPage': currentPage,
      'totalPages': totalPages > 0 ? totalPages : 1,
      'totalCount': totalCount,
      'pageSize': pageSize,
      'hasMore': hasMore,
    };
  }

  Future<List<Transaction>> _getTransactionsFromTransactions() async {
    try {
      final response = await _apiClient.get(
        '/transactions/',
        useCustomerToken: false,
        queryParameters: {'limit': '100', 'mode': 'checkin'},
      );

      final list = _extractList(response);
      final result = <Transaction>[];

      for (final item in list) {
        final m = _asMap(item);
        if (m == null) continue;
        final normalized = Map<String, dynamic>.from(m);
        normalized['details'] = normalized['details'] ?? [];

        // ✅ Extract location from nested details[0].sale_event.location
        if (normalized['details'] != null &&
            normalized['details'] is List &&
            (normalized['details'] as List).isNotEmpty) {
          final firstDetail = normalized['details'][0];
          if (firstDetail is Map<String, dynamic>) {
            final saleEvent =
                firstDetail['sale_event'] ?? firstDetail['saleEvent'];
            if (saleEvent is Map<String, dynamic>) {
              final loc = saleEvent['location'];
              if (loc is Map<String, dynamic>) {
                if ((normalized['location_name'] == null ||
                        normalized['location_name'].toString().isEmpty) &&
                    (loc['name'] ?? '').toString().isNotEmpty) {
                  normalized['location_name'] = loc['name'];
                }
                if ((normalized['event_location_name'] == null ||
                        normalized['event_location_name'].toString().isEmpty) &&
                    (loc['name'] ?? '').toString().isNotEmpty) {
                  normalized['event_location_name'] = loc['name'];
                }
                if ((normalized['location_id'] == null) && loc['id'] != null) {
                  normalized['location_id'] = loc['id'];
                }
              }
              if ((normalized['location_name'] == null ||
                      normalized['location_name'].toString().isEmpty) &&
                  (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                normalized['location_name'] = saleEvent['location_name'];
              }
              if ((normalized['event_location_name'] == null ||
                      normalized['event_location_name'].toString().isEmpty) &&
                  (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                normalized['event_location_name'] = saleEvent['location_name'];
              }
              if ((normalized['location_id'] == null) &&
                  saleEvent['location_id'] != null) {
                normalized['location_id'] = saleEvent['location_id'];
              }
            }
          }
        }

        result.add(Transaction.fromJson(normalized));
      }

      return result;
    } catch (e) {
      try {
        final response = await _apiClient.get(
          '/transactions/',
          useCustomerToken: true,
          queryParameters: {'limit': '100', 'mode': 'checkin'},
        );

        final list = _extractList(response);
        final result = <Transaction>[];

        for (final item in list) {
          final m = _asMap(item);
          if (m == null) continue;
          final normalized = Map<String, dynamic>.from(m);
          normalized['details'] = normalized['details'] ?? [];

          // ✅ Extract location from nested details[0].sale_event.location
          if (normalized['details'] != null &&
              normalized['details'] is List &&
              (normalized['details'] as List).isNotEmpty) {
            final firstDetail = normalized['details'][0];
            if (firstDetail is Map<String, dynamic>) {
              final saleEvent =
                  firstDetail['sale_event'] ?? firstDetail['saleEvent'];
              if (saleEvent is Map<String, dynamic>) {
                final loc = saleEvent['location'];
                if (loc is Map<String, dynamic>) {
                  if ((normalized['location_name'] == null ||
                          normalized['location_name'].toString().isEmpty) &&
                      (loc['name'] ?? '').toString().isNotEmpty) {
                    normalized['location_name'] = loc['name'];
                  }
                  if ((normalized['event_location_name'] == null ||
                          normalized['event_location_name']
                              .toString()
                              .isEmpty) &&
                      (loc['name'] ?? '').toString().isNotEmpty) {
                    normalized['event_location_name'] = loc['name'];
                  }
                  if ((normalized['location_id'] == null) &&
                      loc['id'] != null) {
                    normalized['location_id'] = loc['id'];
                  }
                }
                if ((normalized['location_name'] == null ||
                        normalized['location_name'].toString().isEmpty) &&
                    (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                  normalized['location_name'] = saleEvent['location_name'];
                }
                if ((normalized['event_location_name'] == null ||
                        normalized['event_location_name'].toString().isEmpty) &&
                    (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                  normalized['event_location_name'] =
                      saleEvent['location_name'];
                }
                if ((normalized['location_id'] == null) &&
                    saleEvent['location_id'] != null) {
                  normalized['location_id'] = saleEvent['location_id'];
                }
              }
            }
          }

          result.add(Transaction.fromJson(normalized));
        }

        return result;
      } catch (e2) {
        throw Exception('Gagal load /transactions/: $e2 (awal: $e)');
      }
    }
  }

  Future<Transaction> getTransactionById(String id) async {
    try {
      final response = await _apiClient.get(
        '/transactions/detail/$id',
        useCustomerToken: false,
      );

      final obj = _extractObject(response);
      if (obj != null) {
        final normalized = Map<String, dynamic>.from(obj);
        normalized['details'] = normalized['details'] ?? [];

        // ✅ Extract location from nested details[0].sale_event.location
        if (normalized['details'] != null &&
            normalized['details'] is List &&
            (normalized['details'] as List).isNotEmpty) {
          final firstDetail = normalized['details'][0];
          if (firstDetail is Map<String, dynamic>) {
            final saleEvent =
                firstDetail['sale_event'] ?? firstDetail['saleEvent'];
            if (saleEvent is Map<String, dynamic>) {
              final loc = saleEvent['location'];
              if (loc is Map<String, dynamic>) {
                if ((normalized['location_name'] == null ||
                        normalized['location_name'].toString().isEmpty) &&
                    (loc['name'] ?? '').toString().isNotEmpty) {
                  normalized['location_name'] = loc['name'];
                }
                if ((normalized['event_location_name'] == null ||
                        normalized['event_location_name'].toString().isEmpty) &&
                    (loc['name'] ?? '').toString().isNotEmpty) {
                  normalized['event_location_name'] = loc['name'];
                }
                if ((normalized['location_id'] == null) && loc['id'] != null) {
                  normalized['location_id'] = loc['id'];
                }
              }
              if ((normalized['location_name'] == null ||
                      normalized['location_name'].toString().isEmpty) &&
                  (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                normalized['location_name'] = saleEvent['location_name'];
              }
              if ((normalized['event_location_name'] == null ||
                      normalized['event_location_name'].toString().isEmpty) &&
                  (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                normalized['event_location_name'] = saleEvent['location_name'];
              }
              if ((normalized['location_id'] == null) &&
                  saleEvent['location_id'] != null) {
                normalized['location_id'] = saleEvent['location_id'];
              }
            }
          }
        }

        return Transaction.fromJson(normalized);
      }
    } catch (e) {
      // Error handling
    }

    throw Exception('Transaksi tidak ditemukan');
  }

  Future<Transaction> getTransactionByOrderId(String orderId) async {
    try {
      final response = await _apiClient.get(
        '/transactions/order/$orderId',
        useCustomerToken: false,
      );

      final obj = _extractObject(response);
      if (obj != null) {
        final normalized = Map<String, dynamic>.from(obj);
        normalized['details'] = normalized['details'] ?? [];

        // ✅ Extract location from nested details[0].sale_event.location
        if (normalized['details'] != null &&
            normalized['details'] is List &&
            (normalized['details'] as List).isNotEmpty) {
          final firstDetail = normalized['details'][0];
          if (firstDetail is Map<String, dynamic>) {
            final saleEvent =
                firstDetail['sale_event'] ?? firstDetail['saleEvent'];
            if (saleEvent is Map<String, dynamic>) {
              final loc = saleEvent['location'];
              if (loc is Map<String, dynamic>) {
                if ((normalized['location_name'] == null ||
                        normalized['location_name'].toString().isEmpty) &&
                    (loc['name'] ?? '').toString().isNotEmpty) {
                  normalized['location_name'] = loc['name'];
                }
                if ((normalized['event_location_name'] == null ||
                        normalized['event_location_name'].toString().isEmpty) &&
                    (loc['name'] ?? '').toString().isNotEmpty) {
                  normalized['event_location_name'] = loc['name'];
                }
                if ((normalized['location_id'] == null) && loc['id'] != null) {
                  normalized['location_id'] = loc['id'];
                }
              }
              if ((normalized['location_name'] == null ||
                      normalized['location_name'].toString().isEmpty) &&
                  (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                normalized['location_name'] = saleEvent['location_name'];
              }
              if ((normalized['event_location_name'] == null ||
                      normalized['event_location_name'].toString().isEmpty) &&
                  (saleEvent['location_name'] ?? '').toString().isNotEmpty) {
                normalized['event_location_name'] = saleEvent['location_name'];
              }
              if ((normalized['location_id'] == null) &&
                  saleEvent['location_id'] != null) {
                normalized['location_id'] = saleEvent['location_id'];
              }
            }
          }
        }

        return Transaction.fromJson(normalized);
      }
    } catch (_) {}

    throw Exception('Transaksi tidak ditemukan');
  }

  Future<Map<String, dynamic>> sendWhatsappReceipt(String transactionId) async {
    final id = transactionId.trim();
    if (id.isEmpty) {
      throw Exception(
        'Transaction ID kosong (ini yang bikin URL jadi //send-whatsapp)',
      );
    }

    try {
      final response = await _apiClient.post(
        '/transactions/$id/send-whatsapp',
        body: const {},
        useCustomerToken: false,
      );

      final obj = _extractObject(response);
      if (obj != null) {
        return {'success': true, 'sent_to': obj['sent_to']?.toString() ?? ''};
      }
      return {'success': false};
    } catch (e) {
      throw Exception('Gagal mengirim struk: ${_extractErrorMessage(e)}');
    }
  }

  Future<Map<String, dynamic>> sendWhatsappReceiptToPhone(
    String transactionId,
    String phone,
  ) async {
    final id = transactionId.trim();
    if (id.isEmpty) throw Exception('Transaction ID kosong');

    // ✅ Coba ekstrak numeric ID dari format booking-123
    String resolvedId = id;
    if (id.toLowerCase().startsWith('booking-')) {
      final parts = id.split('-');
      if (parts.length >= 2 && int.tryParse(parts[1]) != null) {
        resolvedId = 'booking-${parts[1]}'; // pastikan lowercase
      }
    }

    final normalizedPhone = phone.trim();
    if (normalizedPhone.isEmpty) throw Exception('Nomor WhatsApp kosong');

    // ✅ Normalisasi nomor ke format 628xxx
    String normalizePhone(String p) {
      String digits = p.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.startsWith('0')) {
        digits = '62${digits.substring(1)}';
      } else if (!digits.startsWith('62')) {
        digits = '62$digits';
      }
      return digits;
    }

    final formattedPhone = normalizePhone(normalizedPhone);

    try {
      final response = await _apiClient.post(
        '/transactions/$resolvedId/send-whatsapp',
        body: {'phone': formattedPhone},
        useCustomerToken: false,
      );

      final obj = _extractObject(response);
      if (obj != null) {
        // ✅ Cek apakah backend report success di body-nya
        final bodySuccess = obj['success'] == true || obj['ok'] == true;
        final msg = obj['message']?.toString() ?? '';

        if (!bodySuccess && msg.isNotEmpty) {
          throw Exception(msg);
        }

        return {
          'success': true,
          'sent_to': obj['sent_to']?.toString() ?? formattedPhone,
        };
      }
      return {'success': true, 'sent_to': formattedPhone};
    } catch (e) {
      throw Exception('Gagal mengirim struk: ${_extractErrorMessage(e)}');
    }
  }

  Future<Map<String, dynamic>> sendEmailReceipt(
    String transactionId,
    String email,
  ) async {
    final id = transactionId.trim();
    if (id.isEmpty) {
      throw Exception('Transaction ID kosong');
    }

    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty) {
      throw Exception('Email kosong');
    }

    try {
      final response = await _apiClient.post(
        '/transactions/$id/send-email',
        body: {'email': normalizedEmail},
        useCustomerToken: false,
      );

      final obj = _extractObject(response);
      if (obj != null) {
        return {
          'success': true,
          'sent_to': obj['sent_to']?.toString() ?? normalizedEmail,
        };
      }
      return {'success': true, 'sent_to': normalizedEmail};
    } catch (e) {
      throw Exception(
        'Gagal mengirim struk via email: ${_extractErrorMessage(e)}',
      );
    }
  }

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

  Future<Map<String, dynamic>> syncPaymentStatus(
    String orderId, {
    bool useCustomerToken = false,
  }) async {
    return await _apiClient.midtransSyncPublic(
      orderId,
      useCustomerToken: useCustomerToken,
    );
  }

  Future<Map<String, dynamic>> midtransWebhookNotification({
    required String orderId,
    required String transactionStatus,
    required String paymentType,
    required String grossAmount,
    String? fraudStatus,
  }) async {
    return await _apiClient.midtransWebhookNotification(
      orderId: orderId,
      transactionStatus: transactionStatus,
      paymentType: paymentType,
      grossAmount: grossAmount,
      fraudStatus: fraudStatus,
    );
  }
}
