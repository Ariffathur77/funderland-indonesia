import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/add_on_draft.dart';
import 'package:funderland_indonesia/models/event_add_on.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/repositories/event_addon_repository.dart';

class EventManagementRepository {
  final ApiClient _apiClient;

  EventManagementRepository({required ApiClient apiClient})
    : _apiClient = apiClient;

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

      final events = dataMap['events'];
      if (events is List) return events;
    }

    if (root['events'] is List) return root['events'] as List;

    return const [];
  }

  Map<String, dynamic> _extractPagination(dynamic response) {
    final root = _asMap(response);
    if (root == null) return {};

    final pg = _asMap(root['pagination']);
    if (pg != null) return pg;

    final dataMap = _asMap(root['data']);
    if (dataMap != null) {
      final meta = _asMap(dataMap['meta']);
      if (meta != null) return meta;

      final links = _asMap(dataMap['links']);
      if (links != null) return {'links': links};
    }

    return {};
  }

  void _applySortParams(Map<String, String> queryParams, String sortBy) {
    final s = sortBy.trim();
    if (s == 'price_desc') {
      queryParams['sort_by'] = 'ticket_price';
      queryParams['sort_dir'] = 'desc';
      queryParams['sort'] = 'price_desc';
      return;
    }
    if (s == 'price_asc') {
      queryParams['sort_by'] = 'ticket_price';
      queryParams['sort_dir'] = 'asc';
      queryParams['sort'] = 'price_asc';
      return;
    }
    queryParams['sort_by'] = s;
  }

  Future<Map<String, dynamic>> getEvents({
    String? query,
    int? locationId,
    String? sortBy,
    int page = 1,
    int perPage = 20,
    bool useCustomerToken = false,
    bool noAuth = false, // ← tambah ini
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'per_page': perPage.toString(),
    };

    final q = query?.trim();
    if (q != null && q.isNotEmpty) {
      queryParams['q'] = q;
      queryParams['search'] = q;
    }
    if (locationId != null) {
      queryParams['location_id'] = locationId.toString();
      queryParams['location'] = locationId.toString();
    }
    final s = sortBy?.trim();
    if (s != null && s.isNotEmpty) _applySortParams(queryParams, s);

    // ✅ TAMBAH BLOK INI — bypass ApiClient kalau noAuth
    if (noAuth) {
      final uri = Uri.parse(
        '${_apiClient.baseUrl}/events',
      ).replace(queryParameters: queryParams);
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      );
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(response.body);
      final list = _extractList(decoded);
      final events = <EventManagement>[];
      for (final item in list) {
        final m = _asMap(item);
        if (m != null) events.add(EventManagement.fromJson(m));
      }
      return {'events': events, 'pagination': _extractPagination(decoded)};
    }

    // kode existing
    print(
      "[EventManagementRepository] GET /events params=$queryParams useCustomerToken=$useCustomerToken",
    );
    final response = await _apiClient.get(
      '/events',
      queryParameters: queryParams,
      useCustomerToken: useCustomerToken,
    );
    final list = _extractList(response);
    final events = <EventManagement>[];
    for (final item in list) {
      final m = _asMap(item);
      if (m != null) events.add(EventManagement.fromJson(m));
    }
    return {'events': events, 'pagination': _extractPagination(response)};
  }

  Future<List<EventManagement>> getActiveEvents({
    bool useCustomerToken = false,
    bool noAuth = false,
  }) async {
    if (noAuth) {
      // ✅ Hit langsung tanpa token
      final uri = Uri.parse('\${_apiClient.baseUrl}/events/active');
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode != 200) {
        throw Exception('HTTP \${response.statusCode}');
      }

      final decoded = jsonDecode(response.body);
      final list = _extractList(decoded);
      final events = <EventManagement>[];
      for (final item in list) {
        final m = _asMap(item);
        if (m != null) events.add(EventManagement.fromJson(m));
      }
      return events;
    }

    final response = await _apiClient.get(
      '/events/active',
      useCustomerToken: useCustomerToken,
    );

    final list = _extractList(response);
    final events = <EventManagement>[];
    for (final item in list) {
      final m = _asMap(item);
      if (m != null) events.add(EventManagement.fromJson(m));
    }
    return events;
  }

  Future<EventManagement> getEventById(
    int eventId, {
    bool useCustomerToken = false,
  }) async {
    final response = await _apiClient.get(
      '/events/$eventId',
      useCustomerToken: useCustomerToken,
    );
    final root = _asMap(response);
    if (root == null) throw Exception('Invalid response format');

    final data = _asMap(root['data']);
    return EventManagement.fromJson(data ?? root);
  }

  /// Get event booking info for QR code flow
  /// Returns event details, authentication status, and next step instruction
  Future<Map<String, dynamic>> getEventBookingInfo(
    int eventId, {
    bool useCustomerToken = false,
  }) async {
    final response = await _apiClient.get(
      '/events/$eventId/booking-info',
      useCustomerToken: useCustomerToken,
    );
    return response as Map<String, dynamic>;
  }

  Future<EventManagement> createEvent(EventManagement event) async {
    // ✅ jika ada bytes (web) → upload bytes
    if (event.bannerBytes != null && event.bannerBytes!.isNotEmpty) {
      final fields = <String, String>{
        'name': event.name,
        'description': event.description ?? '',
        'ticket_price': (event.ticketPrice ?? 0).toString(),
        'weekend_price': (event.weekendPrice ?? (event.ticketPrice ?? 0))
            .toString(),
        'companion_ticket_price': (event.companionTicketPrice ?? 0).toString(),
        'companion_weekend_price':
            (event.companionWeekendPrice ?? (event.companionTicketPrice ?? 0))
                .toString(),
        'free_companion': event.freeCompanion.toString(),
        // ✅ WAJIB - selalu kirim meskipun false
        'cash_enabled': event.cashEnabled.toString(),
        'midtrans_enabled': event.midtransEnabled.toString(),
        'promo_enabled': event.promoEnabled.toString(),
        // ✅ FIXED: Hanya kirim promo_price jika > 0
        if (event.promoEnabled && (event.promoPrice ?? 0) > 0)
          'promo_price': event.promoPrice.toString(),
        if (event.promoEnabled && (event.promoWeekendPrice ?? 0) > 0)
          'promo_weekend_price': event.promoWeekendPrice.toString(),
        // ✅ promo period
        if (event.promoEnabled && event.promoStartDate != null)
          'promo_start_date': event.promoStartDate!.toIso8601String(),
        if (event.promoEnabled && event.promoEndDate != null)
          'promo_end_date': event.promoEndDate!.toIso8601String(),
        if (event.percent != null) 'percent': event.percent.toString(),
        'start_date': event.startDate.toIso8601String(),
        'end_date': event.endDate.toIso8601String(),
        'category_id': event.category.id.toString(),
        'location_id': event.location.id.toString(),
        'device_ids': event.devices.isNotEmpty
            ? event.devices.map((d) => d.id.toString()).join(',')
            : '',
      };

      final response = await _apiClient.multipartPostBytes(
        '/events',
        fields: fields,
        fileField: 'banner_image',
        bytes: event.bannerBytes!,
        filename: event.bannerFileName ?? 'banner.jpg',
      );

      final root = _asMap(response);
      if (root == null) throw Exception('Invalid response format');

      final data = _asMap(root['data']);
      return EventManagement.fromJson(data ?? root);
    }

    // ✅ normal JSON (tanpa upload file)
    final body = <String, dynamic>{
      'name': event.name,
      'description': event.description,
      'ticket_price': event.ticketPrice,
      'weekend_price': event.weekendPrice,
      'companion_ticket_price': event.companionTicketPrice,
      'companion_weekend_price': event.companionWeekendPrice,
      'free_companion': event.freeCompanion,
      // ✅ WAJIB - selalu kirim meskipun false
      'cash_enabled': event.cashEnabled,
      'midtrans_enabled': event.midtransEnabled,
      'promo_enabled': event.promoEnabled,
      // ✅ FIXED: Hanya kirim promo_price jika > 0
      'promo_price': (event.promoEnabled && (event.promoPrice ?? 0) > 0)
          ? event.promoPrice
          : null,
      'promo_weekend_price':
          (event.promoEnabled && (event.promoWeekendPrice ?? 0) > 0)
          ? event.promoWeekendPrice
          : null,
      // ✅ promo period
      'promo_start_date': event.promoEnabled
          ? event.promoStartDate?.toIso8601String()
          : null,
      'promo_end_date': event.promoEnabled
          ? event.promoEndDate?.toIso8601String()
          : null,
      'percent': event.percent,
      'start_date': event.startDate.toIso8601String(),
      'end_date': event.endDate.toIso8601String(),
      'banner_image': event.bannerImage,
      'category_id': event.category.id,
      'location_id': event.location.id,
      'device_ids': event.devices.map((d) => d.id).toList(),
    };

    final response = await _apiClient.post('/events', body: body);

    final root = _asMap(response);
    if (root == null) throw Exception('Invalid response format');

    final data = _asMap(root['data']);
    return EventManagement.fromJson(data ?? root);
  }

  Future<EventManagement> updateEvent(
    int eventId,
    EventManagement event,
  ) async {
    // ✅ jika ada bytes (web) → upload bytes
    if (event.bannerBytes != null && event.bannerBytes!.isNotEmpty) {
      final fields = <String, String>{
        'name': event.name,
        'description': event.description ?? '',
        'ticket_price': (event.ticketPrice ?? 0).toString(),
        'weekend_price': (event.weekendPrice ?? (event.ticketPrice ?? 0))
            .toString(),
        'companion_ticket_price': (event.companionTicketPrice ?? 0).toString(),
        'companion_weekend_price':
            (event.companionWeekendPrice ?? (event.companionTicketPrice ?? 0))
                .toString(),
        'free_companion': event.freeCompanion.toString(),
        // ✅ WAJIB - selalu kirim meskipun false
        'cash_enabled': event.cashEnabled.toString(),
        'midtrans_enabled': event.midtransEnabled.toString(),
        'promo_enabled': event.promoEnabled.toString(),
        // ✅ FIXED: Hanya kirim promo_price jika > 0
        if (event.promoEnabled && (event.promoPrice ?? 0) > 0)
          'promo_price': event.promoPrice.toString(),
        if (event.promoEnabled && (event.promoWeekendPrice ?? 0) > 0)
          'promo_weekend_price': event.promoWeekendPrice.toString(),
        // ✅ promo period
        if (event.promoEnabled && event.promoStartDate != null)
          'promo_start_date': event.promoStartDate!.toIso8601String(),
        if (event.promoEnabled && event.promoEndDate != null)
          'promo_end_date': event.promoEndDate!.toIso8601String(),
        if (event.percent != null) 'percent': event.percent.toString(),
        'start_date': event.startDate.toIso8601String(),
        'end_date': event.endDate.toIso8601String(),
        'category_id': event.category.id.toString(),
        'location_id': event.location.id.toString(),
        'device_ids': event.devices.isNotEmpty
            ? event.devices.map((d) => d.id.toString()).join(',')
            : '',
      };

      print(
        '[updateEvent] id=$eventId bytes=\${event.bannerBytes?.length} '
        'file=\${event.bannerFileName} bannerImage=\${event.bannerImage}',
      );

      final response = await _apiClient.multipartPutBytes(
        '/events/$eventId',
        fields: fields,
        fileField: 'banner_image',
        bytes: event.bannerBytes!,
        filename: event.bannerFileName ?? 'banner.jpg',
      );

      final root = _asMap(response);
      if (root == null) throw Exception('Invalid response format');

      final data = _asMap(root['data']);
      return EventManagement.fromJson(data ?? root);
    }

    // ✅ normal update JSON
    final body = <String, dynamic>{
      'name': event.name,
      'description': event.description,
      'ticket_price': event.ticketPrice,
      'weekend_price': event.weekendPrice,
      'companion_ticket_price': event.companionTicketPrice,
      'companion_weekend_price': event.companionWeekendPrice,
      'free_companion': event.freeCompanion,
      // ✅ WAJIB - selalu kirim meskipun false
      'cash_enabled': event.cashEnabled,
      'midtrans_enabled': event.midtransEnabled,
      'promo_enabled': event.promoEnabled,
      'promo_price': event.promoEnabled ? event.promoPrice : null,
      'promo_weekend_price': event.promoEnabled
          ? event.promoWeekendPrice
          : null,
      // ✅ promo period
      'promo_start_date': event.promoEnabled
          ? event.promoStartDate?.toIso8601String()
          : null,
      'promo_end_date': event.promoEnabled
          ? event.promoEndDate?.toIso8601String()
          : null,
      'percent': event.percent,
      'start_date': event.startDate.toIso8601String(),
      'end_date': event.endDate.toIso8601String(),
      'category_id': event.category.id,
      'location_id': event.location.id,
      'device_ids': event.devices.map((d) => d.id).toList(),
    };

    if (event.bannerImage != null && event.bannerImage!.startsWith('http')) {
      body['banner_image'] = event.bannerImage;
    }

    final response = await _apiClient.put('/events/$eventId', body: body);

    final root = _asMap(response);
    if (root == null) throw Exception('Invalid response format');

    final data = _asMap(root['data']);
    return EventManagement.fromJson(data ?? root);
  }

  // ✅ FIX
  Future<Map<String, dynamic>> checkHolidays({
    required String startDate,
    required String endDate,
    bool useCustomerToken = false, // ✅ TAMBAH parameter
  }) async {
    final response = await _apiClient.get(
      '/events/check-holidays',
      queryParameters: {'start_date': startDate, 'end_date': endDate},
      useCustomerToken: useCustomerToken, // ✅ TAMBAH ini
    );

    final root = _asMap(response);
    if (root == null) throw Exception('Invalid response checkHolidays');

    final data = _asMap(root['data']);
    return data ?? root;
  }

  Future<void> deleteEvent(int eventId) async {
    await _apiClient.delete('/events/$eventId');
  }
}

/// Extension for managing Event Add-Ons
extension EventWithAddOns on EventManagementRepository {
  /// Save Event (create/update) + Sync Add-Ons in 1 flow
  Future<EventManagement> saveEventWithAddOns({
    required EventManagement event,
    required List<AddOnDraft> addOns,
    required EventAddOnRepository addOnRepo,
  }) async {
    // 1) Save event first
    final bool isEdit = event.id > 0;
    final EventManagement saved = isEdit
        ? await updateEvent(event.id, event)
        : await createEvent(event);

    final eventId = saved.id;
    if (eventId <= 0) {
      throw Exception('Event id tidak valid setelah disimpan.');
    }

    // 2) Sync add-ons
    await syncAddOns(eventId: eventId, drafts: addOns, addOnRepo: addOnRepo);

    return saved;
  }

  /// Sync add-ons:
  /// - Create for drafts with id == null
  /// - Update for drafts with id != null
  /// - Delete items that existed on server but removed from drafts
  Future<void> syncAddOns({
    required int eventId,
    required List<AddOnDraft> drafts,
    required EventAddOnRepository addOnRepo,
  }) async {
    // Ambil data server untuk tahu mana yang harus dihapus
    final serverList = await addOnRepo.listAddOns(eventId);
    final serverIds = serverList.map((e) => e.id).toSet();

    final draftIds = drafts
        .where((d) => d.id != null)
        .map((d) => d.id!)
        .toSet();

    // 1) Delete yang ada di server tapi user hapus di form
    final toDelete = serverIds.difference(draftIds);
    for (final id in toDelete) {
      await addOnRepo.deleteAddOn(eventId, id);
    }

    // 2) Create/Update
    for (final d in drafts) {
      final payload = EventAddOn(
        id: d.id ?? 0,
        eventId: eventId,
        name: d.name,
        price: d.price,
        promoPrice: d.promoPrice,
        promoStartDate: d.promoStartDate,
        promoEndDate: d.promoEndDate,
        isActive: d.isActive,
      );

      if (d.id == null) {
        final created = await addOnRepo.createAddOn(eventId, payload);
        d.id = created.id; // Penting biar state lokal kebaca "sudah tersimpan"
      } else {
        await addOnRepo.updateAddOn(eventId, d.id!, payload);
      }
    }
  }
}
