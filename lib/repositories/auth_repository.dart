import 'dart:convert';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthRepository {
  final ApiClient _apiClient;

  static const String _tokenKey = 'auth_token';
  static const String _userDataKey = 'user_data';

  AuthRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<User> login({
    required String username,
    required String password,
  }) async {
    final response = await _apiClient.post(
      '/auth/login',
      body: {'username': username, 'password': password},
    );

    final Map<String, dynamic> map = _normalizeToMap(response);

    final dynamic payload = (map['data'] != null) ? map['data'] : map;
    if (payload is! Map) throw Exception('Format response login tidak valid');

    final loginResponse = LoginResponse.fromJson({
      'status': map['status'] ?? 'success',
      'message': map['message'] ?? '',
      'data': Map<String, dynamic>.from(payload),
    });

    await _saveSession(loginResponse);
    return loginResponse.user;
  }

  Future<User> register({
    required String name,
    required String username,
    required String email,
    required String phone,
    required String password,
    int? roleId,
  }) async {
    final response = await _apiClient.post(
      '/auth/register',
      body: {
        'name': name,
        'username': username,
        'email': email,
        'phone': phone,
        'password': password,
        if (roleId != null) 'role_id': roleId,
      },
    );

    final Map<String, dynamic> map = _normalizeToMap(response);

    final dynamic payload = (map['data'] != null) ? map['data'] : map;
    if (payload is! Map)
      throw Exception('Format response register tidak valid');

    final loginResponse = LoginResponse.fromJson({
      'status': map['status'] ?? 'success',
      'message': map['message'] ?? '',
      'data': Map<String, dynamic>.from(payload),
    });

    await _saveSession(loginResponse);
    return loginResponse.user;
  }

  Future<User?> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey)?.trim();

    if (token == null || token.isEmpty || token.toLowerCase() == 'null') {
      await _clearSession();
      return null;
    }

    try {
      final response = await _apiClient.get(
        '/auth/me',
        useCustomerToken: false,
      );
      final map = _normalizeToMap(response);

      final dynamic userJson = (map['data'] != null) ? map['data'] : map;
      if (userJson is! Map) return null;

      final user = User.fromJson(Map<String, dynamic>.from(userJson));
      await prefs.setString(_userDataKey, jsonEncode(user.toJson()));
      return user;
    } catch (_) {
      await _clearSession();
      return null;
    }
  }

  Future<void> logout() async {
    try {
      await _apiClient.post('/auth/logout', body: {}, useCustomerToken: false);
    } catch (_) {
      // ignore
    } finally {
      await _clearSession();
    }
  }

  Future<void> forceLogoutLocal() async {
    await _clearSession();
  }

  Future<User?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userData = prefs.getString(_userDataKey);
    if (userData == null || userData.trim().isEmpty) return null;

    try {
      final decoded = jsonDecode(userData);
      if (decoded is Map<String, dynamic>) return User.fromJson(decoded);
      if (decoded is Map)
        return User.fromJson(Map<String, dynamic>.from(decoded));
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _apiClient.post(
      '/auth/change-password',
      body: {
        'old_password': currentPassword,
        'new_password': newPassword,
        'confirm_new_password': newPassword,
      },
      useCustomerToken: false,
    );

    if (response is Map) {
      final map = Map<String, dynamic>.from(response);
      final status = map['status'];
      if (status == true || status == 'success') return;

      final msg = (map['message'] ?? 'Gagal ganti password').toString();
      throw Exception(msg);
    }
  }

  // =========================
  // INTERNAL
  // =========================
  Future<void> _saveSession(LoginResponse loginResponse) async {
    final prefs = await SharedPreferences.getInstance();
    final token = loginResponse.token.trim();

    if (token.isEmpty || token.toLowerCase() == 'null') {
      await _clearSession();
      throw Exception('Token tidak valid dari server');
    }

    await prefs.setString(_tokenKey, token);
    await prefs.setString(
      _userDataKey,
      jsonEncode(loginResponse.user.toJson()),
    );
  }

  Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userDataKey);
  }

  Map<String, dynamic> _normalizeToMap(dynamic response) {
    if (response is Map<String, dynamic>) return response;
    if (response is Map) return Map<String, dynamic>.from(response);

    if (response is String) {
      final decoded = jsonDecode(response);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }

    throw Exception('Response bukan JSON object');
  }
}
