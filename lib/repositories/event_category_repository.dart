import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/event_category.dart';

class EventCategoryRepository {
  final ApiClient _apiClient;

  EventCategoryRepository({required ApiClient apiClient})
    : _apiClient = apiClient;

  Future<List<EventCategory>> getEventCategories() async {
    final response = await _apiClient.get('/event-categories');
    if (response is Map<String, dynamic> && response.containsKey('data')) {
      final data = response['data'];
      if (data is List) {
        return data.map((e) => EventCategory.fromJson(e)).toList();
      }
    }
    return [];
  }

  Future<EventCategory> createEventCategory({
    required String code,
    required String name,
  }) async {
    final response = await _apiClient.post(
      '/event-categories',
      body: {'code': code, 'name': name},
    );

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return EventCategory.fromJson(response['data']);
      } else {
        return EventCategory.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<EventCategory> updateEventCategory({
    required int categoryId,
    required String code,
    required String name,
  }) async {
    final response = await _apiClient.put(
      '/event-categories/$categoryId',
      body: {'code': code, 'name': name},
    );

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return EventCategory.fromJson(response['data']);
      } else {
        return EventCategory.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<void> deleteEventCategory(int categoryId) async {
    await _apiClient.delete('/event-categories/$categoryId');
  }
}
