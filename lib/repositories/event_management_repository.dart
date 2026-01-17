import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/event_management.dart';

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

  /// Mapping sort UI -> query param backend
  void _applySortParams(Map<String, String> queryParams, String sortBy) {
    final s = sortBy.trim();

    // ✅ UI kamu kirim: price_desc / price_asc
    if (s == 'price_desc') {
      // opsi A: umum di backend Laravel
      queryParams['sort_by'] = 'ticket_price';
      queryParams['sort_dir'] = 'desc';

      // opsi B: kalau backend kamu pakai single param "sort"
      queryParams['sort'] = 'price_desc';
      return;
    }

    if (s == 'price_asc') {
      queryParams['sort_by'] = 'ticket_price';
      queryParams['sort_dir'] = 'asc';
      queryParams['sort'] = 'price_asc';
      return;
    }

    // fallback: kalau ternyata backend kamu memang menerima sort_by langsung
    queryParams['sort_by'] = s;
  }

  Future<Map<String, dynamic>> getEvents({
    String? query,
    int? locationId,
    String? sortBy,
    int page = 1,
    int perPage = 20,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'per_page': perPage.toString(),
    };

    final q = query?.trim();
    if (q != null && q.isNotEmpty) {
      // ⚠️ pilih salah satu sebenarnya cukup.
      // aku tetap kirim 2 untuk kompatibilitas, tapi kalau backend kamu jadi aneh,
      // hapus salah satu (biasanya cukup 'search' atau 'q').
      queryParams['q'] = q;
      queryParams['search'] = q;
    }

    // lokasi
    if (locationId != null) {
      queryParams['location_id'] = locationId.toString();
      // kompatibilitas tambahan (kalau backend kamu beda naming)
      queryParams['location'] = locationId.toString();
    }

    // sort
    final s = sortBy?.trim();
    if (s != null && s.isNotEmpty) {
      _applySortParams(queryParams, s);
    }

    // Debug params biar kamu bisa lihat benar2 kepakai
    // ignore: avoid_print
    print("[EventManagementRepository] GET /events params=$queryParams");

    final response = await _apiClient.get(
      '/events',
      queryParameters: queryParams,
    );

    final list = _extractList(response);
    final events = <EventManagement>[];
    for (final item in list) {
      final m = _asMap(item);
      if (m != null) events.add(EventManagement.fromJson(m));
    }

    final pagination = _extractPagination(response);
    return {'events': events, 'pagination': pagination};
  }

  Future<List<EventManagement>> getActiveEvents({
    bool useCustomerToken = false,
  }) async {
    final response = await _apiClient.get(
      '/events/active',
      useCustomerToken: useCustomerToken,
    );
    final list = _extractList(response);

    return list
        .map((e) => _asMap(e))
        .where((e) => e != null)
        .map((e) => EventManagement.fromJson(e!))
        .toList();
  }

  Future<EventManagement> getEventById(int eventId) async {
    final response = await _apiClient.get('/events/$eventId');
    final root = _asMap(response);
    if (root == null) throw Exception('Invalid response format');

    final data = _asMap(root['data']);
    return EventManagement.fromJson(data ?? root);
  }

  Future<EventManagement> createEvent(EventManagement event) async {
    final hasImage =
        event.bannerImage != null &&
        event.bannerImage!.trim().isNotEmpty &&
        !event.bannerImage!.startsWith('http');

    if (hasImage) {
      final fields = <String, String>{
        'name': event.name,
        'description': event.description ?? '',
        'ticket_price': event.ticketPrice.toString(),
        'weekend_price': event.weekendPrice.toString(),
        'companion_ticket_price': event.companionTicketPrice.toString(),
        'companion_weekend_price': event.companionWeekendPrice.toString(),
        'free_companion': event.freeCompanion.toString(),
        'start_date': event.startDate.toIso8601String(),
        'end_date': event.endDate.toIso8601String(),
        'category_id': event.category.id.toString(),
        'location_id': event.location.id.toString(),
        'device_ids': event.devices.isNotEmpty
            ? event.devices.map((d) => d.id.toString()).join(',')
            : '',
      };

      final files = {'banner_image': event.bannerImage!.trim()};

      final response = await _apiClient.multipartPost(
        '/events',
        fields: fields,
        files: files,
      );

      final root = _asMap(response);
      if (root == null) throw Exception('Invalid response format');

      final data = _asMap(root['data']);
      return EventManagement.fromJson(data ?? root);
    }

    final body = <String, dynamic>{
      'name': event.name,
      'description': event.description,
      'ticket_price': event.ticketPrice,
      'weekend_price': event.weekendPrice,
      'companion_ticket_price': event.companionTicketPrice,
      'companion_weekend_price': event.companionWeekendPrice,
      'free_companion': event.freeCompanion,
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
    final hasNewImage =
        event.bannerImage != null &&
        event.bannerImage!.trim().isNotEmpty &&
        !event.bannerImage!.startsWith('http');

    if (hasNewImage) {
      final fields = <String, String>{
        'name': event.name,
        'description': event.description ?? '',
        'ticket_price': event.ticketPrice.toString(),
        'weekend_price': event.weekendPrice.toString(),
        'companion_ticket_price': event.companionTicketPrice.toString(),
        'companion_weekend_price': event.companionWeekendPrice.toString(),
        'free_companion': event.freeCompanion.toString(),
        'start_date': event.startDate.toIso8601String(),
        'end_date': event.endDate.toIso8601String(),
        'category_id': event.category.id.toString(),
        'location_id': event.location.id.toString(),
        'device_ids': event.devices.isNotEmpty
            ? event.devices.map((d) => d.id.toString()).join(',')
            : '',
      };

      final files = {'banner_image': event.bannerImage!.trim()};

      final response = await _apiClient.multipartPut(
        '/events/$eventId',
        fields: fields,
        files: files,
      );

      final root = _asMap(response);
      if (root == null) throw Exception('Invalid response format');

      final data = _asMap(root['data']);
      return EventManagement.fromJson(data ?? root);
    }

    final body = <String, dynamic>{
      'name': event.name,
      'description': event.description,
      'ticket_price': event.ticketPrice,
      'weekend_price': event.weekendPrice,
      'companion_ticket_price': event.companionTicketPrice,
      'companion_weekend_price': event.companionWeekendPrice,
      'free_companion': event.freeCompanion,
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

  Future<void> deleteEvent(int eventId) async {
    await _apiClient.delete('/events/$eventId');
  }
}
