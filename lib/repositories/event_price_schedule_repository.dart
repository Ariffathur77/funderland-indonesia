// lib/repositories/event_price_schedule_repository.dart
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/event_price_schedule.dart';

class EventPriceScheduleRepository {
  final ApiClient _api;
  EventPriceScheduleRepository(this._api);

  Future<List<EventPriceSchedule>> list(int eventId) async {
    final res = await _api.get('/events/$eventId/price-schedules');
    final data = (res['data'] ?? res) as List;
    return data
        .map((e) => EventPriceSchedule.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<EventPriceSchedule> create(int eventId, EventPriceSchedule s) async {
    final res = await _api.post(
      '/events/$eventId/price-schedules',
      body: s.toJson(),
    );
    return EventPriceSchedule.fromJson(
      (res['data'] ?? res) as Map<String, dynamic>,
    );
  }

  Future<EventPriceSchedule> update(
    int eventId,
    int scheduleId,
    EventPriceSchedule s,
  ) async {
    final res = await _api.put(
      '/events/$eventId/price-schedules/$scheduleId',
      body: s.toJson(),
    );
    return EventPriceSchedule.fromJson(
      (res['data'] ?? res) as Map<String, dynamic>,
    );
  }

  Future<void> delete(int eventId, int scheduleId) async {
    await _api.delete('/events/$eventId/price-schedules/$scheduleId');
  }
}
