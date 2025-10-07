import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';

class AuthRepository {
  final ApiClient _apiClient;
  final _storage = const FlutterSecureStorage();
  static const String _tokenKey = 'auth_token';
  static const String _userDataKey = 'user_data';

  AuthRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<User> login({required String phone, required String password}) async {
    print("LOGIN BODY: { phone: $phone, password: $password }");
    final response = await _apiClient.post(
      '/auth/login',
      body: {'phone': phone, 'password': password},
    );
    print("LOGIN RAW RESPONSE: $response");
    print("LOGIN RESPONSE TYPE: ${response.runtimeType}");
    final loginResponse = LoginResponse.fromJson(response);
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
    final loginResponse = LoginResponse.fromJson(response);
    await _saveSession(loginResponse);
    return loginResponse.user;
  }

  Future<User?> tryAutoLogin() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) return null;
    try {
      // Add timeout to prevent hanging
      final response = await _apiClient
          .get('/auth/me')
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () {
              print("Auto-login API call timed out");
              throw Exception("Auto-login timeout");
            },
          );
      final user =
          response is Map<String, dynamic> && response.containsKey('data')
          ? User.fromJson(response['data'])
          : User.fromJson(response);
      await _storage.write(key: _userDataKey, value: jsonEncode(user.toJson()));
      return user;
    } catch (e) {
      print("Auto-login failed: $e");
      await logout();
      return null;
    }
  }

  Future<void> logout() async {
    try {
      // Coba panggil API logout, tapi jangan pedulikan jika gagal
      // karena mungkin token sudah tidak valid.
      await _apiClient.post('/auth/logout', body: {});
    } catch (e) {
      // Abaikan error dari API, yang terpenting adalah membersihkan data lokal.
      print("Gagal menghubungi endpoint logout (diabaikan): $e");
    } finally {
      // SELALU jalankan ini, baik panggilan API berhasil maupun gagal.
      await _clearSession();
    }
  }

  Future<void> _saveSession(LoginResponse loginResponse) async {
    await _storage.write(key: _tokenKey, value: loginResponse.token);
    await _storage.write(
      key: _userDataKey,
      value: jsonEncode(loginResponse.user.toJson()),
    );
  }

  Future<void> _clearSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userDataKey);
  }

  Future<User?> getCurrentUser() async {
    final userData = await _storage.read(key: _userDataKey);
    if (userData == null) return null;

    try {
      final userJson = jsonDecode(userData);
      return User.fromJson(userJson);
    } catch (e) {
      print("Error parsing stored user data: $e");
      return null;
    }
  }
}
