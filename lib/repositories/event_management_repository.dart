import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/event_management.dart';

class EventManagementRepository {
  final ApiClient _apiClient;

  EventManagementRepository({required ApiClient apiClient})
    : _apiClient = apiClient;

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
    if (query != null && query.isNotEmpty) {
      queryParams['q'] = query; // Changed from 'search' to 'q' to match backend
    }
    if (locationId != null) {
      queryParams['location_id'] = locationId.toString();
    }
    if (sortBy != null) {
      queryParams['sort_by'] = sortBy;
    }

    final response = await _apiClient.get(
      '/events',
      queryParameters: queryParams,
    );

    if (response is Map<String, dynamic>) {
      final events = <EventManagement>[];
      final pagination = <String, dynamic>{};

      // Handle paginated response
      if (response.containsKey('data')) {
        final data = response['data'];
        if (data is List) {
          events.addAll(data.map((e) => EventManagement.fromJson(e)));
        }
      }

      // Handle pagination info
      if (response.containsKey('pagination')) {
        pagination.addAll(response['pagination'] as Map<String, dynamic>);
      }

      return {'events': events, 'pagination': pagination};
    }

    return {'events': <EventManagement>[], 'pagination': <String, dynamic>{}};
  }

  Future<List<EventManagement>> getActiveEvents() async {
    final response = await _apiClient.get('/events/active');
    if (response is Map<String, dynamic> && response.containsKey('data')) {
      final data = response['data'];
      if (data is List) {
        return data.map((e) => EventManagement.fromJson(e)).toList();
      }
    }
    return [];
  }

  Future<EventManagement> getEventById(int eventId) async {
    final response = await _apiClient.get('/events/$eventId');

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return EventManagement.fromJson(response['data']);
      } else {
        return EventManagement.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<EventManagement> createEvent(EventManagement event) async {
    // Check if we have an image file to upload
    final hasImage =
        event.bannerImage != null &&
        event.bannerImage!.isNotEmpty &&
        !event.bannerImage!.startsWith('http');

    if (hasImage) {
      // Use multipart upload for events with images
      print('📝 CREATE EVENT WITH IMAGE:');
      print('Image Path: ${event.bannerImage}');

      final fields = {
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
        'device_ids': event.devices.map((d) => d.id.toString()).join(','),
      };

      final files = {'banner_image': event.bannerImage!};

      final response = await _apiClient.multipartPost(
        '/events',
        fields: fields,
        files: files,
      );

      // Handle both direct object response and wrapped response
      if (response is Map<String, dynamic>) {
        if (response.containsKey('data')) {
          return EventManagement.fromJson(response['data']);
        } else {
          return EventManagement.fromJson(response);
        }
      }
    } else {
      // Regular JSON creation without image
      final createData = {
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

      final response = await _apiClient.post('/events', body: createData);

      // Handle both direct object response and wrapped response
      if (response is Map<String, dynamic>) {
        if (response.containsKey('data')) {
          return EventManagement.fromJson(response['data']);
        } else {
          return EventManagement.fromJson(response);
        }
      }
    }

    throw Exception('Invalid response format');
  }

  Future<EventManagement> updateEvent(
    int eventId,
    EventManagement event,
  ) async {
    // Check if we have a new image file to upload
    final hasNewImage =
        event.bannerImage != null &&
        event.bannerImage!.isNotEmpty &&
        !event.bannerImage!.startsWith('http');

    if (hasNewImage) {
      // Use multipart upload for image updates
      print('🔄 UPDATE EVENT WITH IMAGE:');
      print('Event ID: $eventId');
      print('Image Path: ${event.bannerImage}');

      final fields = {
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
        'device_ids': event.devices.map((d) => d.id.toString()).join(','),
        '_method': 'PUT', // Laravel method spoofing for file uploads
      };

      final files = {'banner_image': event.bannerImage!};

      final response = await _apiClient.multipartPut(
        '/events/$eventId',
        fields: fields,
        files: files,
      );

      // Handle both direct object response and wrapped response
      if (response is Map<String, dynamic>) {
        if (response.containsKey('data')) {
          return EventManagement.fromJson(response['data']);
        } else {
          return EventManagement.fromJson(response);
        }
      }
    } else {
      // Regular JSON update without image
      final updateData = {
        'name': event.name,
        'description': event.description,
        'ticket_price': event.ticketPrice,
        'weekend_price': event.weekendPrice,
        'companion_ticket_price': event.companionTicketPrice,
        'companion_weekend_price': event.companionWeekendPrice,
        'free_companion': event.freeCompanion,
        'start_date': event.startDate.toIso8601String(),
        'end_date': event.endDate.toIso8601String(),
        if (event.bannerImage != null && event.bannerImage!.startsWith('http'))
          'banner_image':
              event.bannerImage, // Keep existing URL if no new image
        'category_id': event.category.id,
        'location_id': event.location.id,
        'device_ids': event.devices.map((d) => d.id).toList(),
      };

      print('🔄 UPDATE EVENT REQUEST (NO IMAGE):');
      print('Event ID: $eventId');
      print('Update Data: $updateData');

      final response = await _apiClient.put(
        '/events/$eventId',
        body: updateData,
      );

      // Handle both direct object response and wrapped response
      if (response is Map<String, dynamic>) {
        if (response.containsKey('data')) {
          return EventManagement.fromJson(response['data']);
        } else {
          return EventManagement.fromJson(response);
        }
      }
    }

    throw Exception('Invalid response format');
  }

  Future<void> deleteEvent(int eventId) async {
    await _apiClient.delete('/events/$eventId');
  }
}
