import 'package:flutter/foundation.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/cashier_option.dart';
import 'package:funderland_indonesia/models/login_response.dart';

class UserRepository {
  final ApiClient _apiClient;

  UserRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  /// ⚠️ Endpoint ini biasanya ADMIN/SUPERADMIN saja
  Future<List<User>> getUsers() async {
    try {
      final data = await _apiClient.get('/users/');
      if (data == null || data is! Map<String, dynamic>) return <User>[];

      final usersList = data['data'] as List?;
      if (usersList == null) return <User>[];

      return usersList
          .map((json) {
            try {
              return User.fromJson(json as Map<String, dynamic>);
            } catch (_) {
              return null;
            }
          })
          .whereType<User>()
          .toList();
    } catch (_) {
      return <User>[];
    }
  }

  /// ✅ Untuk dropdown laporan: ambil semua user dari /users/ dan filter berdasarkan role
  Future<List<CashierOption>> getStaffOptionsForReport() async {
    try {
      // Langsung ambil dari /users/ untuk dapat semua role
      final data = await _apiClient.get('/users/');

      if (kDebugMode) {
        print('getStaffOptionsForReport response: $data');
      }

      List<Map<String, dynamic>> list = [];

      if (data is Map<String, dynamic>) {
        final items = (data['data'] as List?) ?? const [];
        list = items
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      // Filter role: 1=superadmin, 2=admin, 3=staff, 4=kasir
      // Exclude: 5=customer dan null/0 (tidak ada role)
      return list
          .map((e) => CashierOption.fromJson(e))
          .where(
            (c) =>
                c.roleId != null &&
                c.roleId != 0 &&
                c.roleId != 5, // exclude customer
          )
          .toList();
    } catch (e) {
      if (kDebugMode) print('getStaffOptionsForReport error: $e');
      return <CashierOption>[];
    }
  }

  /// ✅ Untuk dropdown laporan: kasir, admin, dan superadmin
  Future<List<CashierOption>> getCashiers() async {
    // Panggil method baru yang mengambil dari /users/
    return getStaffOptionsForReport();
  }

  /// ✅ Untuk halaman laporan: jangan pernah call /users/ untuk kasir
  Future<List<CashierOption>> getCashierOptionsForReport() async {
    return getCashiers();
  }

  /// Mengambil user berdasarkan ID (biasanya admin/superadmin)
  Future<User> getUserById(int userId) async {
    final data = await _apiClient.get('/users/$userId');
    final responseData = (data is Map<String, dynamic>) ? data['data'] : null;

    if (responseData is Map<String, dynamic>) {
      return User.fromJson(responseData);
    }
    throw Exception('Invalid response for getUserById');
  }

  /// Membuat user baru
  Future<void> createUser({
    required String name,
    required String username,
    required String email,
    required String phone,
    required String password,
    required int roleId,
    List<int>? locationIds,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      'username': username,
      'email': email,
      'phone': phone,
      'password': password,
      'role_id': roleId,
    };

    if (locationIds != null && locationIds.isNotEmpty) {
      body['location_ids'] = locationIds;
    }

    await _apiClient.post('/users/', body: body);
  }

  /// Mengupdate user yang sudah ada
  Future<void> updateUser({
    required int userId,
    required String name,
    required String username,
    required String email,
    required String phone,
    int? roleId,
    List<int>? locationIds,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      'username': username,
      'email': email,
      'phone': phone,
    };

    if (roleId != null) {
      body['role_id'] = roleId;
    }

    if (locationIds != null && locationIds.isNotEmpty) {
      body['location_ids'] = locationIds;
    }

    await _apiClient.put('/users/$userId', body: body);
  }

  /// Menghapus user berdasarkan ID
  Future<void> deleteUser({required int userId}) async {
    await _apiClient.delete('/users/$userId');
  }

  /// Assign device ke user Gate Keeper
  Future<void> assignDevice({required int userId, int? deviceId}) async {
    await _apiClient.post(
      '/users/$userId/device',
      body: {'device_id': deviceId},
    );
  }

  /// Ambil list semua device
  Future<List<Map<String, dynamic>>> getDevices() async {
    try {
      final data = await _apiClient.get('/devices');
      if (data == null || data is! Map<String, dynamic>) return [];
      final list = data['data'] as List? ?? [];
      return list
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
