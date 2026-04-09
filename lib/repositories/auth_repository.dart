import 'dart:convert';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthRepository {
  final ApiClient _apiClient;

  // Admin keys (harus sama dengan ApiClient)
  static const String _tokenKey = 'auth_token';
  static const String _refreshTokenKey = 'auth_refresh_token';
  static const String _userDataKey = 'user_data';
  static const String _lastLoginAtKey = 'auth_last_login_at';

  AuthRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  // =========================
  // LOGIN (STAFF)
  // =========================
  Future<LoginResponse> login({
    required String username,
    required String password,
  }) async {
    final response = await _apiClient.post(
      '/auth/login',
      body: {'username': username, 'password': password},
      useCustomerToken: false,
    );

    final Map<String, dynamic> map = _normalizeToMap(response);

    // DEBUG: lihat response mentah
    // ignore: avoid_print
    print('LOGIN RESPONSE RAW => $response');
    print('LOGIN MAP KEYS => ${map.keys.toList()}');

    final data = (map['data'] is Map)
        ? Map<String, dynamic>.from(map['data'])
        : <String, dynamic>{};

    // DEBUG: lihat data
    // ignore: avoid_print
    print('LOGIN DATA => $data');

    final token = (data['token'] ?? map['token'] ?? map['access_token'] ?? '')
        .toString()
        .trim();

    final refreshToken = (data['refresh_token'] ?? map['refresh_token'] ?? '')
        .toString()
        .trim();

    // ✅ Handle case dimana user adalah String (bukan Map)
    final userJson = _normalizeToMap(data['user']);

    // DEBUG: lihat user
    // ignore: avoid_print
    print('LOGIN USER => $userJson');

    final loginResponse = LoginResponse.fromJson({
      'status': map['status'] ?? 'success',
      'message': map['message'] ?? '',
      'data': {'token': token, 'refresh_token': refreshToken, 'user': userJson},
    });

    // ✅ single source of truth (ApiClient)
    await _apiClient.saveSession(
      isCustomer: false,
      token: token,
      refreshToken: refreshToken,
      user: userJson,
    );

    return loginResponse;
  }

  // =========================
  // REGISTER (STAFF)
  // =========================
  Future<LoginResponse> register({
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
      useCustomerToken: false,
    );

    final Map<String, dynamic> map = _normalizeToMap(response);

    final data = (map['data'] is Map)
        ? Map<String, dynamic>.from(map['data'])
        : <String, dynamic>{};

    final token = (data['token'] ?? map['token'] ?? map['access_token'] ?? '')
        .toString()
        .trim();

    final refreshToken = (data['refresh_token'] ?? map['refresh_token'] ?? '')
        .toString()
        .trim();

    // ✅ Handle case dimana user adalah String (bukan Map)
    final userJson = _normalizeToMap(data['user']);

    final loginResponse = LoginResponse.fromJson({
      'status': map['status'] ?? 'success',
      'message': map['message'] ?? '',
      'data': {'token': token, 'refresh_token': refreshToken, 'user': userJson},
    });

    // ✅ sama seperti login (jangan _saveSession lama)
    await _apiClient.saveSession(
      isCustomer: false,
      token: token,
      refreshToken: refreshToken,
      user: userJson,
    );

    return loginResponse;
  }

  // =========================
  // AUTO LOGIN (STAFF)
  // =========================
  Future<LoginResponse?> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();

    final token = prefs.getString(_tokenKey)?.trim() ?? '';
    final refreshToken = prefs.getString(_refreshTokenKey)?.trim() ?? '';

    // ignore: avoid_print
    print('[AuthRepo] tryAutoLogin - token exists: ${token.isNotEmpty}');

    final tokenEmpty = token.isEmpty || token.toLowerCase() == 'null';
    final refreshEmpty =
        refreshToken.isEmpty || refreshToken.toLowerCase() == 'null';

    if (tokenEmpty && refreshEmpty) {
      // ignore: avoid_print
      print('[AuthRepo] tryAutoLogin - no token found, clearing session');
      await _clearSession();
      return null;
    }

    // ✅ akan refresh otomatis jika token expired (401)
    try {
      // ignore: avoid_print
      print('[AuthRepo] tryAutoLogin - calling /auth/me...');

      final me = await _apiClient.safeGetMe(useCustomerToken: false);

      // ignore: avoid_print
      print(
        '[AuthRepo] tryAutoLogin - /auth/me response: ${me?.keys ?? "null"}',
      );

      if (me == null) {
        // ignore: avoid_print
        print('[AuthRepo] tryAutoLogin - /auth/me returned null');
        await _clearSession();
        return null;
      }

      // Ensure required fields are present
      final id = me['id'] ?? me['user_id'];
      // ignore: avoid_print
      print('[AuthRepo] tryAutoLogin - user id: $id');

      if (id == null) {
        // ignore: avoid_print
        print(
          '[AuthRepo] tryAutoLogin - no id found in response, clearing session',
        );
        await _clearSession();
        return null;
      }

      // ✅ karena backend /me sudah lengkap:
      final user = User.fromJson(Map<String, dynamic>.from(me));
      await prefs.setString(_userDataKey, jsonEncode(user.toJson()));

      // ✅ token bisa berubah setelah refresh -> ambil ulang
      final newToken = prefs.getString(_tokenKey)?.trim() ?? '';
      final newRefresh = prefs.getString(_refreshTokenKey)?.trim() ?? '';

      // If still no token after refresh, fail
      if (newToken.isEmpty) {
        await _clearSession();
        return null;
      }

      // ignore: avoid_print
      print('[AuthRepo] tryAutoLogin - SUCCESS, returning LoginResponse');

      return LoginResponse.fromJson({
        'status': 'success',
        'message': 'auto_login',
        'data': {
          'token': newToken,
          'refresh_token': newRefresh,
          'user': user.toJson(),
        },
      });
    } catch (e) {
      // ignore: avoid_print
      print('[AuthRepo] tryAutoLogin error: $e');
      await _clearSession();
      return null;
    }
  }

  // =========================
  // LOGOUT
  // =========================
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

  // =========================
  // REFRESH CURRENT USER DATA
  // =========================
  Future<User> refreshCurrentUser() async {
    final me = await _apiClient.safeGetMe(useCustomerToken: false);

    if (me == null) {
      throw Exception('Gagal refresh user data');
    }
    final prefs = await SharedPreferences.getInstance();

    // ✅ karena backend /me sudah lengkap:
    final meMap = Map<String, dynamic>.from(me);
    final user = User.fromJson(meMap);

    // ✅ SIMPAN SESSION LAGI BIAR SAMA KAYAK LOGIN MANUAL
    // token bisa berubah kalau barusan auto-refresh, jadi ambil ulang dari prefs
    final latestToken = prefs.getString(_tokenKey)?.trim() ?? '';
    final latestRefresh = prefs.getString(_refreshTokenKey)?.trim() ?? '';

    await _apiClient.saveSession(
      isCustomer: false,
      token: latestToken,
      refreshToken: latestRefresh,
      user: meMap,
    );

    // ✅ optional: tetap simpan user_data versi model kamu
    await prefs.setString(_userDataKey, jsonEncode(user.toJson()));

    return user;
  }

  // =========================
  // CURRENT USER (LOCAL)
  // =========================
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

  // =========================
  // CHANGE PASSWORD
  // =========================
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
  // RESET PASSWORD SIMPLE (NO OTP)
  // =========================
  Future<void> resetPasswordSimple({
    required String username,
    required String newPassword,
  }) async {
    final response = await _apiClient.post(
      '/auth/reset-password-simple',
      body: {
        'username': username,
        'new_password': newPassword,
        'confirm_new_password': newPassword,
      },
      useCustomerToken: false, // ✅ ini endpoint publik (tanpa token)
    );

    // Normalisasi response biar aman (Map/String)
    final map = _normalizeToMap(response);

    // Banyak backend balikin:
    // {status:true/false, message:"..."} atau {status:"success"/"error"}
    final status = map['status'];
    final ok = status == true || status == 'success' || status == 'ok';

    if (ok) return;

    final msg = (map['message'] ?? 'Gagal reset password').toString();
    throw Exception(msg);
  }

  // =========================
  // CLEAR SESSION (admin)
  // =========================
  Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_userDataKey);
    await prefs.remove(
      _lastLoginAtKey,
    ); // ✅ penting biar konsisten dengan ApiClient
  }

  // =========================
  // NORMALIZE (WITH CLEAR ERROR MESSAGE)
  // =========================
  Map<String, dynamic> _normalizeToMap(dynamic response) {
    // ✅ Sudah Map
    if (response is Map<String, dynamic>) return response;
    if (response is Map) return Map<String, dynamic>.from(response);

    // ✅ Response adalah String - coba decode JSON
    if (response is String) {
      final s = response.trim();
      if (s.isEmpty) return <String, dynamic>{};

      try {
        final decoded = jsonDecode(s);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {
        // Bukan JSON, berarti server balik string (biasanya route tag / debug)
      }

      // ❌ Server balik string bukan JSON - throw error jelas
      throw Exception(
        'Server tidak mengirim JSON. Response: "$s".\n'
        'Kemungkinan routing backend salah atau endpoint tidak ditemukan.',
      );
    }

    // ❌ Tipe lain yang tidak dikenali
    throw Exception(
      'Response bukan JSON object atau Map: ${response.runtimeType}',
    );
  }

  ApiClient get apiClient => _apiClient;
}
