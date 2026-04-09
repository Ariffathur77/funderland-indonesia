import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/event_add_on.dart';

class EventAddOnRepository {
  final ApiClient _api;
  EventAddOnRepository(this._api);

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
    final dm = _asMap(data);
    if (dm != null) {
      final inner = dm['data'];
      if (inner is List) return inner;
      final items = dm['items'];
      if (items is List) return items;
      final addons = dm['add_ons'] ?? dm['addons'];
      if (addons is List) return addons;
    }
    final addons = root['add_ons'] ?? root['addons'];
    if (addons is List) return addons;
    return const [];
  }

  /// Get all add-ons for an event
  Future<List<EventAddOn>> listAddOns(int eventId) async {
    final res = await _api.get(
      '/events/$eventId/add-ons',
      useCustomerToken: false,
    );
    final list = _extractList(res);
    return list
        .map((e) => _asMap(e))
        .whereType<Map<String, dynamic>>()
        .map(EventAddOn.fromJson)
        .toList();
  }

  /// Get only active add-ons for an event
  Future<List<EventAddOn>> listActiveAddOns(int eventId) async {
    final all = await listAddOns(eventId);
    return all.where((a) => a.isActive).toList();
  }

  /// Get single add-on by ID
  Future<EventAddOn> getAddOn(int eventId, int addOnId) async {
    final res = await _api.get('/events/$eventId/add-ons/$addOnId');
    final root = _asMap(res) ?? {};
    final data = _asMap(root['data']) ?? root;
    return EventAddOn.fromJson(data);
  }

  /// Create new add-on
  Future<EventAddOn> createAddOn(int eventId, EventAddOn a) async {
    final body = {
      'name': a.name,
      'price': a.price,
      'promo_price': a.promoPrice,
      'promo_start_date': a.promoStartDate?.toIso8601String(),
      'promo_end_date': a.promoEndDate?.toIso8601String(),
      'is_active': a.isActive,
      'print_qr': a.printQr,
    };
    final res = await _api.post('/events/$eventId/add-ons', body: body);
    final root = _asMap(res) ?? {};
    final data = _asMap(root['data']) ?? root;
    return EventAddOn.fromJson(data);
  }

  /// Update existing add-on
  Future<EventAddOn> updateAddOn(int eventId, int addOnId, EventAddOn a) async {
    final body = {
      'name': a.name,
      'price': a.price,
      'promo_price': a.promoPrice,
      'promo_start_date': a.promoStartDate?.toIso8601String(),
      'promo_end_date': a.promoEndDate?.toIso8601String(),
      'is_active': a.isActive,
      'print_qr': a.printQr,
    };
    final res = await _api.put('/events/$eventId/add-ons/$addOnId', body: body);
    final root = _asMap(res) ?? {};
    final data = _asMap(root['data']) ?? root;
    return EventAddOn.fromJson(data);
  }

  /// Delete add-on
  Future<void> deleteAddOn(int eventId, int addOnId) async {
    await _api.delete('/events/$eventId/add-ons/$addOnId');
  }

  /// Toggle add-on active status
  Future<EventAddOn> toggleActive(
    int eventId,
    int addOnId,
    bool isActive,
  ) async {
    final body = {'is_active': isActive};
    final res = await _api.put('/events/$eventId/add-ons/$addOnId', body: body);
    final root = _asMap(res) ?? {};
    final data = _asMap(root['data']) ?? root;
    return EventAddOn.fromJson(data);
  }
}
