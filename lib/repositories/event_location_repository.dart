import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/event_location.dart';

class EventLocationRepository {
  final ApiClient _apiClient;

  EventLocationRepository({required ApiClient apiClient})
    : _apiClient = apiClient;

  Future<List<EventLocation>> getEventLocations() async {
    try {
      final response = await _apiClient.get('/event-locations');

      if (response == null) {
        return [];
      }

      if (response is! Map<String, dynamic>) {
        return [];
      }

      if (response.containsKey('data')) {
        final data = response['data'];
        if (data is List) {
          final locations = data
              .map((e) {
                try {
                  return EventLocation.fromJson(e);
                } catch (err) {
                  return null;
                }
              })
              .where((loc) => loc != null)
              .cast<EventLocation>()
              .toList();
          return locations;
        } else {}
      } else {}
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<EventLocation> createEventLocation({
    required String name,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    final response = await _apiClient.post(
      '/event-locations',
      body: {
        'name': name,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
      },
    );

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return EventLocation.fromJson(response['data']);
      } else {
        return EventLocation.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<EventLocation> updateEventLocation({
    required int locationId,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    final response = await _apiClient.put(
      '/event-locations/$locationId',
      body: {
        'name': name,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
      },
    );

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return EventLocation.fromJson(response['data']);
      } else {
        return EventLocation.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<EventLocation> getEventLocationById(int locationId) async {
    final response = await _apiClient.get('/event-locations/$locationId');

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return EventLocation.fromJson(response['data']);
      } else {
        return EventLocation.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<void> deleteEventLocation(int locationId) async {
    await _apiClient.delete('/event-locations/$locationId');
  }
}
