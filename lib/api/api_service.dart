// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/device.dart';
import '../models/event_category.dart';
import '../models/event_location.dart';
import '../models/user.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class ApiService {
  final String _baseUrl =
      "https://f026fdeeb819.ngrok-free.app"; // Pastikan URL ngrok Anda aktif
  String get baseUrl => _baseUrl;

  final _storage = const FlutterSecureStorage();

  // --- Helper Token & Response ---
  Future<String?> getToken() async => await _storage.read(key: 'auth_token');
  Future<void> _saveToken(String token) async =>
      await _storage.write(key: 'auth_token', value: token);
  Future<void> deleteToken() async => await _storage.delete(key: 'auth_token');

  dynamic _handleResponse(http.Response response) {
    final statusCode = response.statusCode;
    if (statusCode >= 200 && statusCode < 300) {
      if (response.statusCode == 204 || response.body.isEmpty) return null;
      final jsonResponse = jsonDecode(response.body);
      return jsonResponse['data'];
    } else if (statusCode == 401 || statusCode == 403) {
      deleteToken();
      throw ApiException('Sesi telah berakhir, silakan login kembali.');
    } else {
      print("====== SERVER ERROR RESPONSE (CODE: $statusCode) ======");
      print(response.body);
      print("======================================================");
      try {
        final jsonResponse = jsonDecode(response.body);
        final errors = jsonResponse['errors'];
        if (errors != null) {
          final prettyError = const JsonEncoder.withIndent(
            '  ',
          ).convert(errors);
          throw ApiException("Validasi gagal:\n$prettyError");
        } else {
          final message =
              jsonResponse['message'] ?? 'Terjadi kesalahan pada server.';
          throw ApiException(message.toString());
        }
      } catch (e) {
        throw ApiException(
          "Gagal memproses respons error dari server. Body:\n${response.body}",
        );
      }
    }
  }

  // --- Helper Request ---
  Future<Map<String, String>> _getJsonHeaders() async {
    String? token = await getToken();
    return {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=UTF-8',
    };
  }

  Future<dynamic> _get(String endpoint) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/$endpoint'),
      headers: await _getJsonHeaders(),
    );
    return _handleResponse(response);
  }

  Future<dynamic> _postJson(String endpoint, Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/$endpoint'),
      headers: await _getJsonHeaders(),
      body: jsonEncode(body),
    );
    return _handleResponse(response);
  }

  Future<dynamic> _putJson(String endpoint, Map<String, dynamic> body) async {
    final response = await http.put(
      Uri.parse('$_baseUrl/$endpoint'),
      headers: await _getJsonHeaders(),
      body: jsonEncode(body),
    );
    return _handleResponse(response);
  }

  Future<dynamic> _delete(String endpoint) async {
    final response = await http.delete(
      Uri.parse('$_baseUrl/$endpoint'),
      headers: await _getJsonHeaders(),
    );
    return _handleResponse(response);
  }

  // ==========================================================
  // FUNGSI HELPER YANG HILANG
  // ==========================================================
  Map<String, dynamic> _transformJsonForRequest(
    Map<String, dynamic> originalJson,
  ) {
    final correctedJson = Map<String, dynamic>.from(originalJson);
    if (correctedJson['category'] is Map) {
      correctedJson['category_id'] = correctedJson['category']['id'];
    }
    if (correctedJson['location'] is Map) {
      correctedJson['location_id'] = correctedJson['location']['id'];
    }
    if (correctedJson['devices'] is List) {
      correctedJson['device_ids'] = (correctedJson['devices'] as List)
          .map((d) => d['id'])
          .toList();
    }
    correctedJson.remove('category');
    correctedJson.remove('location');
    correctedJson.remove('devices');
    return correctedJson;
  }

  Future<dynamic> _sendMultipartRequest(
    String method,
    String endpoint,
    Map<String, dynamic> fields,
    String imagePath,
  ) async {
    final token = await getToken();
    final uri = Uri.parse('$_baseUrl/$endpoint');
    final request = http.MultipartRequest(method, uri);

    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Accept'] = 'application/json';

    final transformedFields = _transformJsonForRequest(fields);

    transformedFields.forEach((key, value) {
      if (value != null && key != 'banner_image') {
        if (value is List) {
          request.fields[key] = jsonEncode(value);
        } else {
          request.fields[key] = value.toString();
        }
      }
    });

    final file = await http.MultipartFile.fromPath(
      'banner_image',
      imagePath,
      contentType: MediaType('image', 'jpeg'),
    );
    request.files.add(file);

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    return _handleResponse(response);
  }

  // --- Autentikasi ---
  Future<User> register({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode({
        'name': name,
        'phone': phone,
        'email': email,
        'password': password,
      }),
    );
    final data = _handleResponse(response);
    return User.fromJson(data);
  }

  Future<User> login(String phone, String password) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode({'phone': phone, 'password': password}),
    );
    final data = _handleResponse(response);
    await _saveToken(data['token']);
    return await getUserProfile();
  }

  Future<User> getUserProfile() async {
    final data = await _get('auth/me');
    return User.fromJson(data);
  }

  // --- Event Management ---
  Future<List<EventManagement>> getEvents({String? query}) async {
    String endpoint = 'event-management';
    if (query != null && query.isNotEmpty) {
      endpoint += '?search=$query';
    }
    final data = await _get(endpoint) as List;
    return data.map((item) => EventManagement.fromJson(item)).toList();
  }

  Future<EventManagement> getEventById(int id) async {
    final data = await _get('event-management/$id');
    return EventManagement.fromJson(data);
  }

  Future<EventManagement> createEvent(EventManagement event) async {
    final eventJson = event.toJson();
    final imagePath = event.bannerImage;
    if (imagePath != null && !imagePath.startsWith('http')) {
      final data = await _sendMultipartRequest(
        'POST',
        'event-management',
        eventJson,
        imagePath,
      );
      return EventManagement.fromJson(data);
    } else {
      final correctedJson = _transformJsonForRequest(eventJson);
      final data = await _postJson('event-management', correctedJson);
      return EventManagement.fromJson(data);
    }
  }

  Future<EventManagement> updateEvent(int id, EventManagement event) async {
    final eventJson = event.toJson();
    final imagePath = event.bannerImage;
    if (imagePath != null && !imagePath.startsWith('http')) {
      final fieldsWithMethod = Map<String, dynamic>.from(eventJson)
        ..addAll({'_method': 'PUT'});
      final data = await _sendMultipartRequest(
        'POST',
        'event-management/$id',
        fieldsWithMethod,
        imagePath,
      );
      return EventManagement.fromJson(data);
    } else {
      final correctedJson = _transformJsonForRequest(eventJson);
      final data = await _putJson('event-management/$id', correctedJson);
      return EventManagement.fromJson(data);
    }
  }

  Future<void> deleteEvent(int id) async {
    await _delete('event-management/$id');
  }

  // --- Event Category ---
  Future<List<EventCategory>> getEventCategories() async {
    final data = await _get('event-categories') as List;
    return data.map((item) => EventCategory.fromJson(item)).toList();
  }

  Future<EventCategory> createEventCategory({
    required String code,
    required String name,
  }) async {
    final data = await _postJson('event-categories', {
      'code': code,
      'name': name,
    });
    return EventCategory.fromJson(data);
  }

  Future<EventCategory> updateEventCategory({
    required int categoryId,
    required String code,
    required String name,
  }) async {
    final data = await _putJson('event-categories/$categoryId', {
      'code': code,
      'name': name,
    });
    return EventCategory.fromJson(data);
  }

  Future<void> deleteEventCategory(int categoryId) async {
    await _delete('event-categories/$categoryId');
  }

  // --- Event Location ---
  Future<List<EventLocation>> getEventLocations() async {
    final data = await _get('event-locations') as List;
    return data.map((item) => EventLocation.fromJson(item)).toList();
  }

  Future<EventLocation> createEventLocation(EventLocation location) async {
    final data = await _postJson('event-locations', location.toJson());
    return EventLocation.fromJson(data);
  }

  Future<EventLocation> updateEventLocation(
    int locationId,
    EventLocation location,
  ) async {
    final data = await _putJson(
      'event-locations/$locationId',
      location.toJson(),
    );
    return EventLocation.fromJson(data);
  }

  Future<void> deleteEventLocation(int locationId) async {
    await _delete('event-locations/$locationId');
  }

  // --- Device ---
  Future<List<Device>> getDevices() async {
    final data = await _get('devices') as List;
    return data.map((item) => Device.fromJson(item)).toList();
  }

  Future<Device> createDevice({
    required String name,
    String? description,
  }) async {
    final data = await _postJson('devices', {
      'name': name,
      'description': description,
    });
    return Device.fromJson(data);
  }

  Future<Device> updateDevice({
    required int deviceId,
    required String name,
    String? description,
  }) async {
    final data = await _putJson('devices/$deviceId', {
      'name': name,
      'description': description,
    });
    return Device.fromJson(data);
  }

  Future<void> deleteDevice(int deviceId) async {
    await _delete('devices/$deviceId');
  }
}
