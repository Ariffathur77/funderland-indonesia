import 'dart:convert';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CustomerAuthRepository {
  final ApiClient _apiClient;

  static const String _tokenKey = 'customer_auth_token';
  static const String _userDataKey = 'customer_user_data';

  /// Optional debug flag
  final bool debug;

  CustomerAuthRepository({required ApiClient apiClient, this.debug = false})
    : _apiClient = apiClient;

  // ===========================================================================
  // DEBUG
  // ===========================================================================
  void _d(String msg) {
    if (debug) {
      // ignore: avoid_print
      print(msg);
    }
  }

  // ===========================================================================
  // JSON HELPERS (robust)
  // ===========================================================================
  Map<String, dynamic>? _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return null;
  }

  List? _asList(dynamic v) {
    if (v is List) return v;
    return null;
  }

  // ===========================================================================
  // SESSION HELPERS
  // ===========================================================================
  Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  Future<void> _saveUserJson(Map<String, dynamic> userJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userDataKey, jsonEncode(userJson));
  }

  Future<void> _saveSessionFromTokenUser({
    required String token,
    required Map<String, dynamic> userJson,
  }) async {
    await _saveToken(token);
    await _saveUserJson(userJson);
  }

  Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userDataKey);
  }

  Future<String?> getCustomerToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  // ===========================================================================
  // PARSING HELPERS
  // ===========================================================================
  bool _isSuccess(Map<String, dynamic> root) {
    final ok = root['ok'];
    if (ok == true) return true;

    final success = root['success'];
    final status = root['status'];

    if (success == true) return true;
    if (status == true) return true;
    if (status is String && status.toLowerCase() == 'success') return true;

    // fallback: kalau ada data/token/user biasanya success
    if (_extractToken(root) != null) return true;
    if (_extractUserJson(root) != null) return true;

    // tambahan: kalau ada "data" list / map juga anggap sukses
    final data = root['data'];
    if (data is List) return true;
    if (data is Map && data.isNotEmpty) return true;

    return false;
  }

  String? _extractToken(Map<String, dynamic> root) {
    final data = _asMap(root['data']);

    final t1 = data?['token'];
    if (t1 is String && t1.trim().isNotEmpty) return t1.trim();

    final t2 = root['token'];
    if (t2 is String && t2.trim().isNotEmpty) return t2.trim();

    final t3 = data?['access_token'];
    if (t3 is String && t3.trim().isNotEmpty) return t3.trim();

    final t4 = root['access_token'];
    if (t4 is String && t4.trim().isNotEmpty) return t4.trim();

    return null;
  }

  Map<String, dynamic>? _extractUserJson(Map<String, dynamic> root) {
    final data = _asMap(root['data']);

    // common: { data: { user: {...} } }
    final u1 = _asMap(data?['user']);
    if (u1 != null && u1.isNotEmpty) return u1;

    // alt: { user: {...} }
    final u2 = _asMap(root['user']);
    if (u2 != null && u2.isNotEmpty) return u2;

    // alt: data langsung user fields
    if (data != null) {
      if (data.containsKey('id') ||
          data.containsKey('phone') ||
          data.containsKey('username')) {
        return data;
      }
    }

    // alt: root langsung user fields
    if (root.containsKey('id') ||
        root.containsKey('phone') ||
        root.containsKey('username')) {
      return root;
    }

    return null;
  }

  String _extractMessage(
    Map<String, dynamic> root, {
    String fallback = 'Error',
  }) {
    final m = root['message'];
    if (m is String && m.trim().isNotEmpty) return m;
    if (m is Map) return m.toString();
    return fallback;
  }

  // ===========================================================================
  // AUTH - LOGIN WITH IDENTIFIER (email or phone)
  // ===========================================================================
  Future<User> login({
    required String identifier,
    required String password,
  }) async {
    final response = await _apiClient.post(
      '/customer/auth/login',
      body: {'identifier': identifier, 'password': password},
      // login tidak butuh token
    );

    final root = _asMap(response);
    if (root == null) {
      throw Exception('Invalid response format from customer login');
    }

    _d('LOGIN: response keys=${root.keys.toList()}');

    if (!_isSuccess(root)) {
      throw Exception(_extractMessage(root, fallback: 'Customer login failed'));
    }

    // Extract data from response
    final data = _asMap(root['data']);
    if (data == null) {
      throw Exception('Invalid response format: missing data');
    }

    // 1) ambil token
    final token = _extractTokenFromData(data);
    _d('LOGIN: extracted token length=${token?.length ?? 0}');
    if (token == null || token.isEmpty) {
      throw Exception('Token tidak ditemukan pada response login customer');
    }

    // 2) ambil user
    final userJson = _extractUserJson(data);
    if (userJson == null || userJson.isEmpty) {
      throw Exception('User data tidak ditemukan pada response login');
    }

    // 3) simpan session
    await _saveToken(token);
    await _saveUserJson(userJson);
    _d('LOGIN: token and user data saved');

    return User.fromJson(userJson);
  }

  String? _extractTokenFromData(Map<String, dynamic> data) {
    final t1 = data['token'];
    if (t1 is String && t1.trim().isNotEmpty) return t1.trim();

    final t2 = data['access_token'];
    if (t2 is String && t2.trim().isNotEmpty) return t2.trim();

    return null;
  }

  Future<User> register({
    required String name,
    required String username,
    String? email,
    String? phone,
    required String password,
  }) async {
    // Build body with only non-null values
    final body = <String, String>{
      'name': name,
      'username': username,
      'password': password,
    };
    if (email != null && email.isNotEmpty) {
      body['email'] = email;
    }
    if (phone != null && phone.isNotEmpty) {
      body['phone'] = phone;
    }

    final response = await _apiClient.post(
      '/customer/auth/register',
      body: body,
    );

    final root = _asMap(response);
    if (root == null) {
      throw Exception('Invalid response format from customer register');
    }

    if (!_isSuccess(root)) {
      throw Exception(
        _extractMessage(root, fallback: 'Customer register failed'),
      );
    }

    final token = _extractToken(root);
    if (token == null || token.isEmpty) {
      // fallback: LoginResponse
      try {
        final lr = LoginResponse.fromJson(root);
        await _saveSession(lr);
        final me = await tryAutoLogin();
        if (me != null) return me;
        return lr.user;
      } catch (_) {
        throw Exception(
          'Token tidak ditemukan pada response register customer',
        );
      }
    }

    // simpan token dulu
    await _saveToken(token);

    final userJson = _extractUserJson(root);
    if (userJson != null && userJson.isNotEmpty) {
      await _saveUserJson(userJson);
    }

    // selalu fetch /me
    final me = await tryAutoLogin();
    if (me != null) {
      // ✅ FIX: Simpan user data dari /me ke SharedPreferences
      // Ini memastikan user data tersedia untuk penggunaan selanjutnya
      await _saveUserJson(me.toJson());
      _d('REGISTER: user data from /me saved');
      return me;
    }

    if (userJson != null && userJson.isNotEmpty) {
      return User.fromJson(userJson);
    }

    // ✅ FIX: Jika userJson kosong tapi token sudah disimpan,
    // coba ambil user data yang sudah tersimpan di SharedPreferences
    try {
      final savedUser = await getCurrentUser();
      if (savedUser != null) {
        _d('REGISTER: using saved user data from SharedPreferences');
        return savedUser;
      }
    } catch (e) {
      _d('REGISTER: getCurrentUser failed: $e');
    }

    throw Exception('User tidak ditemukan setelah register');
  }

  /// Auto-login: token ada → GET /auth/me (pakai customer token)
  Future<User?> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    _d(
      'TRY_AUTO_LOGIN: token_present=${token != null} token_length=${token?.length ?? 0}',
    );
    if (token == null || token.trim().isEmpty) return null;

    try {
      _d('TRY_AUTO_LOGIN: calling /customer/auth/me with customer token');
      final response = await _apiClient.get(
        '/customer/auth/me',
        useCustomerToken: true,
      );
      _d('TRY_AUTO_LOGIN: /me response received, type=${response.runtimeType}');

      final root = _asMap(response);
      if (root == null) {
        // ❌ JANGAN clear session
        _d('TRY_AUTO_LOGIN: root null, response=$response');
        return null;
      }
      _d('TRY_AUTO_LOGIN: root keys=${root.keys.toList()}');

      Map<String, dynamic>? userJson;

      final data = _asMap(root['data']);
      if (data != null) {
        final u = _asMap(data['user']);
        if (u != null && u.isNotEmpty) {
          userJson = u;
        } else if (data.containsKey('id') ||
            data.containsKey('phone') ||
            data.containsKey('username')) {
          userJson = data;
        }
      }

      userJson ??= _extractUserJson(root);

      if (userJson == null || userJson.isEmpty) {
        // ❌ JANGAN clear session
        _d('TRY_AUTO_LOGIN: userJson null or empty, root=$root');
        return null;
      }

      await _saveUserJson(userJson);
      _d('TRY_AUTO_LOGIN: success, user saved');
      return User.fromJson(userJson);
    } on ApiException catch (e) {
      _d('tryAutoLogin ApiException: ${e.statusCode} ${e.message}');

      // ✅ HANYA kalau 401 → token invalid
      if (e.statusCode == 401) {
        await _clearSession();
        _d('TRY_AUTO_LOGIN: 401, session cleared');
      }
      return null;
    } catch (e) {
      _d('tryAutoLogin error: $e');
      // ❌ error lain JANGAN logout
      return null;
    }
  }

  Future<void> logout() async {
    try {
      await _apiClient.post(
        '/customer/auth/logout',
        body: {},
        useCustomerToken: true, // ✅ penting
      );
    } catch (_) {
      // ignore
    } finally {
      await _clearSession();
    }
  }

  Future<User?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userData = prefs.getString(_userDataKey);

    if (userData == null || userData.trim().isEmpty) {
      // auto repair: kalau token ada tapi user kosong, coba /me
      final token = prefs.getString(_tokenKey);
      if (token != null && token.trim().isNotEmpty) {
        return await tryAutoLogin();
      }
      return null;
    }

    try {
      final decoded = jsonDecode(userData);
      final m = _asMap(decoded);
      if (m == null) return null;
      return User.fromJson(m);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveSession(LoginResponse loginResponse) async {
    await _saveSessionFromTokenUser(
      token: loginResponse.token,
      userJson: loginResponse.user.toJson(),
    );
  }

  // ===========================================================================
  // CHANGE PASSWORD
  // ===========================================================================
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    try {
      final response = await _apiClient.post(
        '/customer/auth/change-password',
        body: {
          'old_password': oldPassword,
          'new_password': newPassword,
          'confirm_new_password': confirmNewPassword,
        },
        useCustomerToken: true, // ✅ penting
      );

      final root = _asMap(response);
      if (root == null) {
        throw Exception('Invalid response format from change password');
      }

      if (_isSuccess(root)) return;

      throw Exception(
        _extractMessage(root, fallback: 'Failed to change password'),
      );
    } catch (e) {
      if (e is ApiException) {
        throw Exception(e.message);
      }
      rethrow;
    }
  }

  // ===========================================================================
  // RESET PASSWORD - REQUEST OTP (STEP 1)
  // ===========================================================================
  Future<void> resetPasswordRequestOTP({
    String? email,
    String? phone,
  }) async {
    // Use whichever is provided as identifier
    final identifier = email?.isNotEmpty == true ? email : phone;
    if (identifier == null || identifier.isEmpty) {
      throw Exception('Email atau phone harus diisi');
    }

    final response = await _apiClient.post(
      '/customer/auth/reset-password/request',
      body: {'identifier': identifier},
      useCustomerToken: false, // endpoint publik (tanpa token)
    );

    final root = _asMap(response);
    if (root == null) {
      throw Exception('Invalid response format from reset password request');
    }

    if (!_isSuccess(root)) {
      throw Exception(_extractMessage(root, fallback: 'Failed to request OTP'));
    }
  }

  // ===========================================================================
  // RESET PASSWORD - VERIFY OTP & SET NEW PASSWORD (STEP 2)
  // ===========================================================================
  Future<void> resetPasswordVerifyOTP({
    String? email,
    String? phone,
    required String otp,
    required String newPassword,
  }) async {
    // Use whichever is provided as identifier
    final identifier = email?.isNotEmpty == true ? email : phone;
    if (identifier == null || identifier.isEmpty) {
      throw Exception('Email atau phone harus diisi');
    }

    final response = await _apiClient.post(
      '/customer/auth/reset-password/verify',
      body: {
        'identifier': identifier,
        'otp': otp,
        'new_password': newPassword,
        'confirm_new_password': newPassword,
      },
      useCustomerToken: false, // endpoint publik (tanpa token)
    );

    final root = _asMap(response);
    if (root == null) {
      throw Exception('Invalid response format from reset password verify');
    }

    if (!_isSuccess(root)) {
      throw Exception(
        _extractMessage(
          root,
          fallback: 'Failed to verify OTP and reset password',
        ),
      );
    }
  }

  // ===========================================================================
  // WHATSAPP SEND
  // ===========================================================================
  /// Default `useCustomerToken=false` karena endpoint gateway seringnya staff/admin.
  /// Kalau endpoint /send-message kamu customer-protected, panggil dengan useCustomerToken:true.
  Future<Map<String, dynamic>> sendTicketBarcodeViaWhatsApp({
    required String transactionId,
    required String customerPhone,
    required String barcodeMessage,
    bool useCustomerToken = false,
  }) async {
    final response = await _apiClient.post(
      '/send-message',
      body: {
        'number': customerPhone,
        'message': barcodeMessage,
        'qrCode': transactionId,
      },
      useCustomerToken: useCustomerToken,
    );

    final root = _asMap(response);
    if (root == null) {
      throw Exception('Invalid response format from /send-message');
    }
    return root;
  }

  //! ===========================================================================
  //! CUSTOMER TRANSACTIONS
  //! ===========================================================================
  Future<List<Map<String, dynamic>>> getCustomerTransactions({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    // ✅ FIX: Tambahkan retry logic untuk 500 error
    int maxRetries = 3;
    int retryCount = 0;

    while (retryCount < maxRetries) {
      try {
        final response = await _apiClient.get(
          '/customer/transactions',
          useCustomerToken: true,
          queryParameters: {
            if (searchQuery != null && searchQuery.trim().isNotEmpty)
              'search': searchQuery.trim(),
            if (startDate != null)
              'start_date': startDate.toIso8601String().split('T')[0],
            if (endDate != null)
              'end_date': endDate.toIso8601String().split('T')[0],
          },
        );

        final out = <Map<String, dynamic>>[];

        // 1) response map: {data:[...]} atau {data:{transactions:[...]}}
        final root = _asMap(response);
        if (root != null) {
          if (!_isSuccess(root)) {
            throw Exception(_extractMessage(root, fallback: 'API Error'));
          }

          final data = root['data'];

          final listA = _asList(data);
          if (listA != null) {
            for (final item in listA) {
              final m = _asMap(item);
              if (m != null) out.add(m);
            }
            _d('CustomerTransactions: ${out.length} items (data list)');
            return out;
          }

          final dataMap = _asMap(data);
          if (dataMap != null) {
            final nested = _asList(dataMap['transactions']);
            if (nested != null) {
              for (final item in nested) {
                final m = _asMap(item);
                if (m != null) out.add(m);
              }
              _d(
                'CustomerTransactions: ${out.length} items (data.transactions)',
              );
              return out;
            }
          }

          // kalau tidak ada list di data, bisa jadi backend return list langsung tapi dibungkus aneh
          _d('CustomerTransactions: no list found in map response');
          return out;
        }

        // 2) response list langsung
        final listRoot = _asList(response);
        if (listRoot != null) {
          for (final item in listRoot) {
            final m = _asMap(item);
            if (m != null) out.add(m);
          }
          _d('CustomerTransactions: ${out.length} items (root list)');
          return out;
        }

        throw Exception('Invalid response format for customer transactions');
      } on ApiException catch (e) {
        _d(
          'getCustomerTransactions ApiException: ${e.statusCode} ${e.message}',
        );
        // ✅ FIX: Retry untuk 500 error
        if (e.statusCode == 500) {
          retryCount++;
          if (retryCount < maxRetries) {
            _d(
              'getCustomerTransactions: 500 error, retrying ($retryCount/$maxRetries)',
            );
            await Future.delayed(Duration(seconds: 1));
            continue;
          } else {
            throw Exception(
              'Terjadi kesalahan pada server saat mengambil data transaksi. (${e.message})',
            );
          }
        }
        rethrow;
      }
    }

    throw Exception(
      'Gagal mengambil data transaksi setelah $maxRetries percobaan',
    );
  }

  Future<Map<String, dynamic>> getCustomerTransactionById(
    String transactionId,
  ) async {
    // ✅ Use the new unified endpoint for both POS and Booking transactions
    try {
      final response = await _apiClient.get(
        '/transactions/detail/$transactionId',
        useCustomerToken: true,
      );

      final root = _asMap(response);
      if (root != null) {
        // Check for success status
        final success = root['success'];
        final status = root['status'];
        if (success == true ||
            (status is String && status.toLowerCase() == 'success')) {
          // common: {data:{...}}
          final data = _asMap(root['data']);
          if (data != null && data.isNotEmpty) return data;

          // sometimes return object directly
          if (root.containsKey('id')) return root;
        }
      }
    } catch (e) {
      _d('New detail endpoint failed, trying old endpoint. err=$e');
    }

    // Fallback to old endpoint
    try {
      final response = await _apiClient.get(
        '/customer/transactions/$transactionId',
        useCustomerToken: true,
      );

      final root = _asMap(response);
      if (root != null) {
        if (!_isSuccess(root)) {
          throw Exception(_extractMessage(root, fallback: 'API Error'));
        }

        // common: {data:{...}}
        final data = _asMap(root['data']);
        if (data != null && data.isNotEmpty) return data;

        // sometimes return object directly
        if (root.containsKey('id')) return root;
      }
    } catch (e) {
      _d('Old detail endpoint failed too, fallback list. err=$e');
    }

    // 3) fallback: cari dari list (sering list berisi nested tickets)
    final list = await getCustomerTransactions();
    for (final item in list) {
      final id = item['id']?.toString();
      final orderId = item['order_id']?.toString();

      if (id == transactionId || orderId == transactionId) {
        return item;
      }
    }

    throw Exception('Transaksi tidak ditemukan');
  }
}
