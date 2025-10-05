import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/device.dart';

class DeviceRepository {
  final ApiClient _apiClient;

  DeviceRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<List<Device>> getDevices() async {
    final response = await _apiClient.get('/devices');
    if (response is Map<String, dynamic> && response.containsKey('data')) {
      final data = response['data'];
      if (data is List) {
        return data.map((e) => Device.fromJson(e)).toList();
      }
    }
    return [];
  }

  Future<Device> getDeviceById(int deviceId) async {
    final response = await _apiClient.get('/devices/$deviceId');

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return Device.fromJson(response['data']);
      } else {
        return Device.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<Device> createDevice({
    required String name,
    String? description,
  }) async {
    final response = await _apiClient.post(
      '/devices',
      body: {'name': name, if (description != null) 'description': description},
    );

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return Device.fromJson(response['data']);
      } else {
        return Device.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<Device> updateDevice({
    required int deviceId,
    required String name,
    String? description,
  }) async {
    final response = await _apiClient.put(
      '/devices/$deviceId',
      body: {'name': name, if (description != null) 'description': description},
    );

    // Handle both direct object response and wrapped response
    if (response is Map<String, dynamic>) {
      if (response.containsKey('data')) {
        return Device.fromJson(response['data']);
      } else {
        return Device.fromJson(response);
      }
    }
    throw Exception('Invalid response format');
  }

  Future<void> deleteDevice(int deviceId) async {
    await _apiClient.delete('/devices/$deviceId');
  }
}
