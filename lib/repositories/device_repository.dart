import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/device.dart';
import 'package:funderland_indonesia/models/cashier_option.dart';

class DeviceRepository {
  final ApiClient _apiClient;

  /// Asumsi ApiClient.baseUrl = https://domain.com/api/v1
  /// sehingga endpoint devices jadi: "devices", "devices/8", dst.
  ///
  /// Jika ApiClient.baseUrl kamu ternyata sudah ".../api/v1/devices",
  /// ubah _base menjadi "" (kosong).
  static const String _base = '/devices';

  DeviceRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  // -----------------------
  // Helpers
  // -----------------------
  String _path([String? suffix]) {
    final s = (suffix ?? '').trim();
    if (s.isEmpty) return _base;
    // pastikan tidak ada leading slash
    final clean = s.startsWith('/') ? s.substring(1) : s;
    return '$_base/$clean';
  }

  /// Ambil `data` kalau response wrapper {success, data, message}
  /// atau fallback kalau response langsung object/list.
  T _unwrap<T>(dynamic response) {
    if (response is Map<String, dynamic> && response.containsKey('data')) {
      return response['data'] as T;
    }
    return response as T;
  }

  // -----------------------
  // CRUD Devices
  // -----------------------
  Future<List<Device>> getDevices({
    int? locationId,
    String? type,
    int? kasirId,
  }) async {
    final queryParams = <String, String>{};
    if (locationId != null) queryParams['location_id'] = locationId.toString();
    if (type != null && type.trim().isNotEmpty)
      queryParams['type'] = type.trim();
    if (kasirId != null) queryParams['kasir_id'] = kasirId.toString();

    final response = await _apiClient.get(
      _path(), // "devices"
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );

    try {
      final data = _unwrap<dynamic>(response);

      if (data is List) {
        return data
            .whereType<Map<String, dynamic>>()
            .map((e) => Device.fromJson(e))
            .toList();
      }

      // kalau backend suatu saat balikin object tunggal, jangan crash
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Device> getDeviceById(int deviceId) async {
    final response = await _apiClient.get(_path('$deviceId')); // "devices/8"

    final data = _unwrap<dynamic>(response);

    if (data is Map<String, dynamic>) {
      return Device.fromJson(data);
    }

    throw Exception('Invalid response format (expected object)');
  }

  Future<Device> createDevice({
    required String name,
    String? description,
    String? type,
    int? locationId,
    bool? isActive,
    String? apiKey,
    Map<String, dynamic>? connectionDetails,
    List<int>? kasirIds,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      if (description != null) 'description': description,
      if (type != null) 'type': type,
      if (locationId != null) 'location_id': locationId,
      if (isActive != null) 'is_active': isActive,
      if (apiKey != null) 'api_key': apiKey,
      if (connectionDetails != null) 'connection_details': connectionDetails,
      if (kasirIds != null && kasirIds.isNotEmpty) 'kasir_ids': kasirIds,
    };

    final response = await _apiClient.post(
      _path(), // "devices"
      body: body,
    );

    final data = _unwrap<dynamic>(response);

    if (data is Map<String, dynamic>) {
      return Device.fromJson(data);
    }

    throw Exception('Invalid response format (expected object)');
  }

  /// Pakai PATCH untuk update partial (lebih fleksibel).
  /// (Kalau mau tetap PUT, kamu bisa ganti _apiClient.patch -> put)
  Future<Device> updateDevice({
    required int deviceId,
    String? name,
    String? description,
    String? type,
    int? locationId,
    bool? isActive,
    String? apiKey,
    Map<String, dynamic>? connectionDetails,
    List<int>? kasirIds,
  }) async {
    final body = <String, dynamic>{
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (type != null) 'type': type,
      if (locationId != null) 'location_id': locationId,
      if (isActive != null) 'is_active': isActive,
      if (apiKey != null) 'api_key': apiKey,
      if (connectionDetails != null) 'connection_details': connectionDetails,
      if (kasirIds != null) 'kasir_ids': kasirIds,
    };

    final response = await _apiClient.patch(
      _path('$deviceId'), // "devices/8"
      body: body,
    );

    final data = _unwrap<dynamic>(response);

    if (data is Map<String, dynamic>) {
      return Device.fromJson(data);
    }

    throw Exception('Invalid response format (expected object)');
  }

  Future<void> deleteDevice(int deviceId) async {
    await _apiClient.delete(_path('$deviceId')); // "devices/8"
  }

  // -----------------------
  // Printer-specific
  // -----------------------

  Future<List<Map<String, dynamic>>> scanPrinters() async {
    // endpoint sanic kamu: GET /api/v1/devices/scan/printers
    final response = await _apiClient.get(_path('scan/printers'));

    try {
      final data = _unwrap<dynamic>(response);
      if (data is List) {
        return data.whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// NOTE: endpoint ini di backend kamu BELUM ada dari file device_bp yang kamu kirim.
  /// Kalau belum ada, ini pasti 404.
  /// Saran: hapus dulu atau ganti pakai createDevice(type:"printer") sesuai endpoint CRUD.
  Future<Device> registerPrinter({
    required String name,
    required String ipAddress,
    required int port,
    String? description,
    String? apiKey,
    Map<String, dynamic>? connectionDetails,
    int? locationId,
  }) async {
    // Cara yang cocok dengan backend CRUD yang kita buat:
    // POST /api/v1/devices dengan type=printer + connection_details
    final created = await createDevice(
      name: name,
      description: description,
      type: 'printer',
      apiKey: apiKey,
      locationId: locationId,
      connectionDetails: {
        'ip_address': ipAddress,
        'port': port,
        ...(connectionDetails ?? {}),
      },
    );
    return created;
  }

  // -----------------------
  // Cashier-specific (Device Kasir)
  // -----------------------

  /// GET /users/cashiers - Get all cashiers
  Future<List<CashierOption>> getCashiers() async {
    final response = await _apiClient.get('/users/cashiers');

    try {
      final data = _unwrap<dynamic>(response);

      if (data is List) {
        return data
            .whereType<Map<String, dynamic>>()
            .map((e) => CashierOption.fromJson(e))
            .toList();
      }

      return [];
    } catch (_) {
      return [];
    }
  }

  /// GET /devices/{deviceId}/printer-status - Get printer status
  Future<Map<String, dynamic>> getPrinterStatus(int deviceId) async {
    final response = await _apiClient.get(_path('$deviceId/printer-status'));

    try {
      final data = _unwrap<dynamic>(response);

      if (data is Map<String, dynamic>) {
        return data;
      }

      return {};
    } catch (_) {
      return {};
    }
  }

  /// POST /devices/{deviceId}/print-test - Test print
  Future<Map<String, dynamic>> testPrint(int deviceId) async {
    final response = await _apiClient.post(
      _path('$deviceId/print-test'),
      body: {},
    );

    try {
      final data = _unwrap<dynamic>(response);

      if (data is Map<String, dynamic>) {
        return data;
      }

      return {};
    } catch (_) {
      return {};
    }
  }
}
