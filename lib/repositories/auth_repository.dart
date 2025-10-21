import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';

class AuthRepository {
  final ApiClient _apiClient;
  // final _storage = const FlutterSecureStorage();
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
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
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
      await prefs.setString(_userDataKey, jsonEncode(user.toJson()));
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, loginResponse.token);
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

  Future<User?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userData = prefs.getString(_userDataKey);
    if (userData == null) return null;

    try {
      final userJson = jsonDecode(userData);
      return User.fromJson(userJson);
    } catch (e) {
      print("Error parsing stored user data: $e");
      return null;
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    print(
      "CHANGE PASSWORD BODY: { old_password: $currentPassword, new_password: $newPassword, confirm_new_password: $newPassword }",
    );

    try {
      // API client already handles timeouts (30 seconds), no need for additional timeout
      final response = await _apiClient.post(
        '/auth/change-password',
        body: {
          'old_password': currentPassword,
          'new_password': newPassword,
          'confirm_new_password': newPassword,
        },
      );

      print("CHANGE PASSWORD RAW RESPONSE: $response");
      print("CHANGE PASSWORD RESPONSE TYPE: ${response.runtimeType}");

      // Check if response indicates success
      if (response is Map<String, dynamic>) {
        final status = response['status'];
        final message = response['message'];

        if (status == 'success' || status == true) {
          print("Password changed successfully: $message");
          return;
        } else {
          // Provide more specific error messages for faster user feedback
          final errorMessage = message ?? 'Failed to change password';

          // Check for Indonesian backend error messages first
          if (errorMessage.contains('Password lama salah')) {
            throw Exception('Password saat ini salah');
          } else if (errorMessage.contains(
            'Konfirmasi password baru tidak cocok',
          )) {
            throw Exception('Konfirmasi password tidak cocok');
          }

          // Fallback to English error messages
          if (errorMessage.toLowerCase().contains('current password') ||
              errorMessage.toLowerCase().contains('wrong password') ||
              errorMessage.toLowerCase().contains('invalid credentials')) {
            throw Exception('Password saat ini salah');
          } else if (errorMessage.toLowerCase().contains('new password') ||
              errorMessage.toLowerCase().contains('same password')) {
            throw Exception(
              'Password baru tidak boleh sama dengan password saat ini',
            );
          }

          throw Exception(errorMessage);
        }
      } else {
        throw Exception('Invalid response format from server');
      }
    } catch (e) {
      print("CHANGE PASSWORD EXCEPTION: $e");
      print("EXCEPTION TYPE: ${e.runtimeType}");

      // If it's an ApiException from the API client, extract the message
      if (e is ApiException) {
        final errorMessage = e.message;

        // Check for Indonesian backend error messages
        if (errorMessage.contains('Password lama salah')) {
          throw Exception('Password saat ini salah');
        } else if (errorMessage.contains(
          'Konfirmasi password baru tidak cocok',
        )) {
          throw Exception('Konfirmasi password tidak cocok');
        }

        // Otherwise, use the API exception message
        throw Exception(errorMessage);
      }

      // Re-throw other exceptions
      rethrow;
    }
  }
}
