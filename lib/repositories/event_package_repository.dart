// lib/repositories/event_package_repository.dart

import 'dart:convert';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/event_package.dart';

class EventPackageRepository {
  final ApiClient _api;

  EventPackageRepository(ApiClient api) : _api = api;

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
      final packages = dm['packages'];
      if (packages is List) return packages;
    }
    final packages = root['packages'];
    if (packages is List) return packages;
    return const [];
  }

  String _base(int eventId) => '/events/$eventId/packages';

  Future<List<EventPackage>> listPackages(int eventId) async {
    final res = await _api.get(_base(eventId));
    final list = _extractList(res);
    return list
        .map((e) => _asMap(e))
        .whereType<Map<String, dynamic>>()
        .map(EventPackage.fromJson)
        .toList();
  }

  Future<EventPackage> createPackage(int eventId, EventPackage package) async {
    final res = await _api.post(_base(eventId), body: package.toJson());
    final root = _asMap(res) ?? {};
    final data = _asMap(root['data']) ?? root;
    return EventPackage.fromJson(data);
  }

  Future<EventPackage> updatePackage(
    int eventId,
    int packageId,
    EventPackage package,
  ) async {
    final res = await _api.put(
      '${_base(eventId)}/$packageId',
      body: package.toJson(),
    );
    final root = _asMap(res) ?? {};
    final data = _asMap(root['data']) ?? root;
    return EventPackage.fromJson(data);
  }

  Future<void> deletePackage(int eventId, int packageId) async {
    await _api.delete('${_base(eventId)}/$packageId');
  }
}
