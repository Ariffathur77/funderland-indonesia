import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' as dio;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException({required this.message, this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({this.debug = false});

  final bool debug;
  final Duration timeout = const Duration(seconds: 30);

  // Base URL
  // final String baseUrl = "https://updatemediakerja01.com/api/v1";
  // final String whatsappQrUrl =
  //     "https://updatemediakerja01.com/api/v1/bookings/send-qr-only";

  final String baseUrl = "http://127.0.0.1:8000/api/v1";
  final String whatsappQrUrl =
      "http://127.0.0.1:8000/api/v1/bookings/send-qr-only";

  // ===========================
  // STORAGE KEYS
  // ===========================
  static const String _adminTokenKey = 'auth_token';
  static const String _adminRefreshTokenKey = 'auth_refresh_token';
  static const String _adminUserKey = 'user_data';
  static const String _adminLastLoginAtKey = 'auth_last_login_at';

  static const String _customerTokenKey = 'customer_auth_token';
  static const String _customerRefreshTokenKey = 'customer_auth_refresh_token';
  static const String _customerUserKey = 'customer_user_data';
  static const String _customerLastLoginAtKey = 'customer_auth_last_login_at';

  // ===========================
  // REFRESH LOCK (ANTI RACE)
  // ===========================
  bool _isRefreshing = false;
  Completer<bool>? _refreshCompleter;

  // ===========================
  // LOG
  // ===========================
  void _log(String msg) {
    if (debug) debugPrint('[ApiClient] $msg');
  }

  String _mask(String? s) {
    if (s == null) return 'null';
    final t = s.trim();
    if (t.isEmpty) return '(empty)';
    if (t.length <= 12) return t;
    return '${t.substring(0, 12)}...(${t.length})';
  }

  // ===========================
  // SAVE SESSION (CALL AFTER LOGIN)
  // ===========================
  Future<void> saveSession({
    required bool isCustomer,
    required String token,
    required String refreshToken,
    required Map<String, dynamic> user,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final nowIso = DateTime.now().toIso8601String();

    if (isCustomer) {
      await prefs.setString(_customerTokenKey, token.trim());
      await prefs.setString(_customerRefreshTokenKey, refreshToken.trim());
      await prefs.setString(_customerUserKey, jsonEncode(user));
      await prefs.setString(_customerLastLoginAtKey, nowIso);
    } else {
      await prefs.setString(_adminTokenKey, token.trim());
      await prefs.setString(_adminRefreshTokenKey, refreshToken.trim());
      await prefs.setString(_adminUserKey, jsonEncode(user));
      await prefs.setString(_adminLastLoginAtKey, nowIso);
    }
  }

  // Optional helper untuk UI/BLoC (cek masih fresh <= 1 hari)
  Future<bool> isSessionFresh({
    required bool isCustomer,
    Duration maxAge = const Duration(days: 1),
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = isCustomer ? _customerLastLoginAtKey : _adminLastLoginAtKey;
    final s = prefs.getString(key);
    if (s == null || s.isEmpty) return false;

    final dt = DateTime.tryParse(s);
    if (dt == null) return false;

    return DateTime.now().difference(dt) <= maxAge;
  }

  // ===========================
  // ENDPOINT RULES
  // ===========================
  bool _isPublicAuthEndpoint(String endpoint) {
    // Admin/staff auth public
    if (endpoint.startsWith('/auth/login') ||
        endpoint.startsWith('/auth/register') ||
        endpoint.startsWith('/auth/register-customer') ||
        endpoint.startsWith('/auth/refresh') ||
        endpoint.startsWith('/auth/forgot-password') ||
        endpoint.startsWith('/auth/reset-password')) {
      return true;
    }

    // Customer auth public
    if (endpoint.startsWith('/customer/auth/login') ||
        endpoint.startsWith('/customer/auth/register') ||
        endpoint.startsWith('/customer/auth/refresh') ||
        endpoint.startsWith('/customer/auth/forgot-password') ||
        endpoint.startsWith('/customer/auth/reset-password')) {
      return true;
    }

    return false;
  }

  // ===========================
  // TOKEN HELPERS
  // ===========================
  Future<String?> _getToken({required bool useCustomerToken}) async {
    final prefs = await SharedPreferences.getInstance();
    final t = prefs.getString(
      useCustomerToken ? _customerTokenKey : _adminTokenKey,
    );
    return t?.trim();
  }

  Future<String?> _getRefreshToken({required bool useCustomerToken}) async {
    final prefs = await SharedPreferences.getInstance();
    final t = prefs.getString(
      useCustomerToken ? _customerRefreshTokenKey : _adminRefreshTokenKey,
    );
    return t?.trim();
  }

  Future<void> _setTokens({
    required bool useCustomerToken,
    required String accessToken,
    String? refreshToken,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final nowIso = DateTime.now().toIso8601String();

    if (useCustomerToken) {
      await prefs.setString(_customerTokenKey, accessToken.trim());
      if (refreshToken != null && refreshToken.trim().isNotEmpty) {
        await prefs.setString(_customerRefreshTokenKey, refreshToken.trim());
      }
      await prefs.setString(_customerLastLoginAtKey, nowIso);
    } else {
      await prefs.setString(_adminTokenKey, accessToken.trim());
      if (refreshToken != null && refreshToken.trim().isNotEmpty) {
        await prefs.setString(_adminRefreshTokenKey, refreshToken.trim());
      }
      await prefs.setString(_adminLastLoginAtKey, nowIso);
    }
  }

  Future<void> _clearSession({required bool useCustomerToken}) async {
    final prefs = await SharedPreferences.getInstance();
    if (useCustomerToken) {
      await prefs.remove(_customerTokenKey);
      await prefs.remove(_customerRefreshTokenKey);
      await prefs.remove(_customerUserKey);
      await prefs.remove(_customerLastLoginAtKey);
    } else {
      await prefs.remove(_adminTokenKey);
      await prefs.remove(_adminRefreshTokenKey);
      await prefs.remove(_adminUserKey);
      await prefs.remove(_adminLastLoginAtKey);
    }
  }

  /// ✅ FIX: kalau request minta customer token tapi kosong, otomatis pakai admin
  /// (khusus endpoint non-/customer)
  Future<bool> _resolveUseCustomerToken({
    required String endpoint,
    required bool requestedUseCustomer,
  }) async {
    if (!requestedUseCustomer) return false;

    // kalau endpoint memang customer, jangan fallback
    if (endpoint.startsWith('/customer')) return true;

    final customerToken = await _getToken(useCustomerToken: true);
    if (customerToken != null && customerToken.trim().isNotEmpty) {
      return true;
    }

    // customer token kosong -> coba fallback ke admin kalau ada
    final adminToken = await _getToken(useCustomerToken: false);
    if (adminToken != null && adminToken.trim().isNotEmpty) {
      _log(
        'AUTO FALLBACK: endpoint=$endpoint requested customer token but customer token empty -> use admin token',
      );
      return false;
    }

    // dua-duanya kosong, biarkan customer (nanti error session habis)
    return true;
  }

  // ===========================
  // AUTH HEADER
  // ===========================
  Future<Map<String, String>> _getHeaders({
    required String endpoint,
    required bool useCustomerToken,
    bool forceJson = true,
  }) async {
    final isPublic = _isPublicAuthEndpoint(endpoint);

    final headers = <String, String>{
      'Accept': 'application/json',
      if (forceJson) 'Content-Type': 'application/json',
    };

    if (isPublic) return headers;

    final token = await _getToken(useCustomerToken: useCustomerToken);
    _log(
      'HEADERS endpoint=$endpoint useCustomer=$useCustomerToken token=${_mask(token)}',
    );

    if (token == null || token.isEmpty) {
      throw ApiException(
        message: 'Sesi login sudah habis. Silakan login ulang.',
        statusCode: 401,
      );
    }

    final normalized = token.toLowerCase().startsWith('bearer ')
        ? token.substring(7).trim()
        : token.trim();

    headers['Authorization'] = 'Bearer $normalized';
    return headers;
  }

  // ===========================
  // RESPONSE HANDLER
  // ===========================
  dynamic _handleResponse(
    http.Response response, {
    required bool useCustomerToken,
    required String endpoint,
  }) {
    dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.body;
      }

      final ct = response.headers['content-type'] ?? '';
      final snippet = response.body.length > 300
          ? response.body.substring(0, 300)
          : response.body;

      throw ApiException(
        message:
            'Server mengirim respons non-JSON (status ${response.statusCode})\n'
            'content-type: $ct\nbody: $snippet',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    String errorMessage = 'Terjadi kesalahan';

    if (decoded is Map<String, dynamic>) {
      final msg = decoded['message'];
      if (msg is Map<String, dynamic>) {
        errorMessage = msg['error']?.toString() ?? msg.toString();
      } else if (msg is String && msg.trim().isNotEmpty) {
        errorMessage = msg;
      } else if (decoded['error'] is String) {
        errorMessage = decoded['error'];
      } else {
        errorMessage = 'HTTP ${response.statusCode}';
      }
    } else {
      errorMessage = 'HTTP ${response.statusCode}';
    }

    throw ApiException(message: errorMessage, statusCode: response.statusCode);
  }

  // ===========================
  // REFRESH TOKEN (SINGLE-FLIGHT)
  // ===========================
  String _pickTokenFromMap(Map<String, dynamic> m) {
    return (m['access_token'] ??
            m['accessToken'] ??
            m['token'] ??
            m['jwt'] ??
            m['access'] ??
            '')
        .toString()
        .trim();
  }

  String _pickRefreshFromMap(Map<String, dynamic> m) {
    return (m['refresh_token'] ?? m['refreshToken'] ?? m['refresh'] ?? '')
        .toString()
        .trim();
  }

  Future<bool> _refreshAccessTokenOnce({required bool useCustomerToken}) async {
    // kalau ada refresh berjalan, tunggu hasilnya
    if (_isRefreshing) {
      _log('REFRESH WAIT (already refreshing)');
      return await (_refreshCompleter?.future ?? Future.value(false));
    }

    _isRefreshing = true;
    _refreshCompleter = Completer<bool>();

    try {
      final refreshToken = await _getRefreshToken(
        useCustomerToken: useCustomerToken,
      );

      _log(
        'REFRESH START useCustomer=$useCustomerToken refresh=${_mask(refreshToken)}',
      );

      if (refreshToken == null || refreshToken.isEmpty) {
        _log('REFRESH FAIL: no refresh token');
        _refreshCompleter!.complete(false);
        return false;
      }

      final endpoint = useCustomerToken
          ? '/customer/auth/refresh'
          : '/auth/refresh';
      final url = Uri.parse('$baseUrl$endpoint');

      // ✅ kalau backend kamu ternyata butuh key lain, ubah di sini:
      // {'refreshToken': refreshToken} atau {'token': refreshToken}
      final payload = {'refresh_token': refreshToken};

      _log('REFRESH -> POST $url payloadKeys=${payload.keys.toList()}');

      final res = await http
          .post(
            url,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);

      _log('REFRESH RESP status=${res.statusCode} raw=${res.body}');

      if (res.statusCode < 200 || res.statusCode >= 300) {
        _refreshCompleter!.complete(false);
        return false;
      }

      dynamic decoded;
      try {
        decoded = jsonDecode(res.body);
      } catch (e) {
        _log('REFRESH FAIL: response not json: $e');
        _refreshCompleter!.complete(false);
        return false;
      }

      if (decoded is! Map<String, dynamic>) {
        _log('REFRESH FAIL: json is not Map');
        _refreshCompleter!.complete(false);
        return false;
      }

      Map<String, dynamic>? data;
      if (decoded['data'] is Map<String, dynamic>) {
        data = decoded['data'] as Map<String, dynamic>;
      }

      // ambil dari data dulu, kalau kosong fallback ke root
      final newAccess = (data != null ? _pickTokenFromMap(data) : '').isNotEmpty
          ? _pickTokenFromMap(data!)
          : _pickTokenFromMap(decoded);

      final newRefresh =
          (data != null ? _pickRefreshFromMap(data) : '').isNotEmpty
          ? _pickRefreshFromMap(data!)
          : _pickRefreshFromMap(decoded);

      _log(
        'REFRESH PARSE access=${_mask(newAccess)} refresh=${_mask(newRefresh)}',
      );

      if (newAccess.isEmpty) {
        _log('REFRESH FAIL: no new access token in response');
        _refreshCompleter!.complete(false);
        return false;
      }

      await _setTokens(
        useCustomerToken: useCustomerToken,
        accessToken: newAccess,
        refreshToken: newRefresh.isNotEmpty ? newRefresh : null,
      );

      final saved = await _getToken(useCustomerToken: useCustomerToken);
      _log('REFRESH OK savedToken=${_mask(saved)}');

      _refreshCompleter!.complete(true);
      return true;
    } catch (e) {
      _log('REFRESH ERROR: $e');
      _refreshCompleter!.complete(false);
      return false;
    } finally {
      _isRefreshing = false;
    }
  }

  // ===========================
  // AUTO REFRESH WRAPPER (RETRY 1x)
  // ===========================
  Future<T> _requestWithAutoRefresh<T>({
    required bool useCustomerToken,
    required String endpoint,
    required Future<T> Function() request,
  }) async {
    try {
      return await request();
    } on ApiException catch (e) {
      if (e.statusCode != 401) rethrow;

      // endpoint public (login/refresh) jangan loop refresh
      if (_isPublicAuthEndpoint(endpoint)) rethrow;

      // ✅ FIX: kalau refresh token kosong, jangan coba refresh
      final refresh = await _getRefreshToken(
        useCustomerToken: useCustomerToken,
      );
      if (refresh == null || refresh.trim().isEmpty) {
        _log('401 endpoint=$endpoint but no refresh token -> CLEAR + STOP');
        await _clearSession(useCustomerToken: useCustomerToken);
        throw ApiException(
          message: 'Sesi login sudah habis. Silakan login ulang.',
          statusCode: 401,
        );
      }

      _log('401 endpoint=$endpoint -> TRY REFRESH');
      final ok = await _refreshAccessTokenOnce(
        useCustomerToken: useCustomerToken,
      );

      if (!ok) {
        await _clearSession(useCustomerToken: useCustomerToken);
        throw ApiException(
          message: 'Sesi login sudah habis. Silakan login ulang.',
          statusCode: 401,
        );
      }

      _log('RETRY endpoint=$endpoint after refresh');
      return await request(); // retry 1x
    }
  }

  // ===========================
  // HTTP METHODS (✅ already fallback)
  // ===========================
  Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
    bool useCustomerToken = false,
  }) async {
    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    return _requestWithAutoRefresh(
      useCustomerToken: resolvedUseCustomer,
      endpoint: endpoint,
      request: () async {
        Uri url = Uri.parse('$baseUrl$endpoint');
        if (queryParameters != null && queryParameters.isNotEmpty) {
          url = url.replace(
            queryParameters: queryParameters.map(
              (k, v) => MapEntry(k, v.toString()),
            ),
          );
        }

        final headers = await _getHeaders(
          endpoint: endpoint,
          useCustomerToken: resolvedUseCustomer,
        );

        _log('GET $url');
        final response = await http.get(url, headers: headers).timeout(timeout);
        _log('RESP GET $endpoint status=${response.statusCode}');

        return _handleResponse(
          response,
          useCustomerToken: resolvedUseCustomer,
          endpoint: endpoint,
        );
      },
    );
  }

  Future<dynamic> post(
    String endpoint, {
    required Map<String, dynamic> body,
    bool useCustomerToken = false,
  }) async {
    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    return _requestWithAutoRefresh(
      useCustomerToken: resolvedUseCustomer,
      endpoint: endpoint,
      request: () async {
        final url = Uri.parse('$baseUrl$endpoint');
        final headers = await _getHeaders(
          endpoint: endpoint,
          useCustomerToken: resolvedUseCustomer,
        );

        _log('POST $url bodyKeys=${body.keys.toList()}');
        final response = await http
            .post(url, headers: headers, body: jsonEncode(body))
            .timeout(timeout);

        _log('RESP POST $endpoint status=${response.statusCode}');
        return _handleResponse(
          response,
          useCustomerToken: resolvedUseCustomer,
          endpoint: endpoint,
        );
      },
    );
  }

  Future<dynamic> put(
    String endpoint, {
    Map<String, dynamic>? body,
    bool useCustomerToken = false,
  }) async {
    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    return _requestWithAutoRefresh(
      useCustomerToken: resolvedUseCustomer,
      endpoint: endpoint,
      request: () async {
        final url = Uri.parse('$baseUrl$endpoint');
        final headers = await _getHeaders(
          endpoint: endpoint,
          useCustomerToken: resolvedUseCustomer,
        );

        _log('PUT $url');
        final response = await http
            .put(
              url,
              headers: headers,
              body: body != null ? jsonEncode(body) : null,
            )
            .timeout(timeout);

        _log('RESP PUT $endpoint status=${response.statusCode}');
        return _handleResponse(
          response,
          useCustomerToken: resolvedUseCustomer,
          endpoint: endpoint,
        );
      },
    );
  }

  Future<dynamic> patch(
    String endpoint, {
    Map<String, dynamic>? body,
    bool useCustomerToken = false,
  }) async {
    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    return _requestWithAutoRefresh(
      useCustomerToken: resolvedUseCustomer,
      endpoint: endpoint,
      request: () async {
        final url = Uri.parse('$baseUrl$endpoint');
        final headers = await _getHeaders(
          endpoint: endpoint,
          useCustomerToken: resolvedUseCustomer,
        );

        _log('PATCH $url');
        final response = await http
            .patch(
              url,
              headers: headers,
              body: body != null ? jsonEncode(body) : null,
            )
            .timeout(timeout);

        _log('RESP PATCH $endpoint status=${response.statusCode}');
        return _handleResponse(
          response,
          useCustomerToken: resolvedUseCustomer,
          endpoint: endpoint,
        );
      },
    );
  }

  Future<dynamic> delete(
    String endpoint, {
    bool useCustomerToken = false,
  }) async {
    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    return _requestWithAutoRefresh(
      useCustomerToken: resolvedUseCustomer,
      endpoint: endpoint,
      request: () async {
        final url = Uri.parse('$baseUrl$endpoint');
        final headers = await _getHeaders(
          endpoint: endpoint,
          useCustomerToken: resolvedUseCustomer,
        );

        _log('DELETE $url');
        final response = await http
            .delete(url, headers: headers)
            .timeout(timeout);

        _log('RESP DELETE $endpoint status=${response.statusCode}');
        return _handleResponse(
          response,
          useCustomerToken: resolvedUseCustomer,
          endpoint: endpoint,
        );
      },
    );
  }

  // ===========================
  // MULTIPART (Dio) + AUTO REFRESH (✅ fallback + stop refresh if none)
  // ===========================
  Future<dynamic> multipartPost(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, String>? files,
    bool useCustomerToken = false,
  }) async {
    return _multipart(
      method: 'POST',
      endpoint: endpoint,
      fields: fields,
      files: files,
      useCustomerToken: useCustomerToken,
    );
  }

  Future<dynamic> multipartPut(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, String>? files,
    bool useCustomerToken = false,
  }) async {
    return _multipart(
      method: 'PUT',
      endpoint: endpoint,
      fields: fields,
      files: files,
      useCustomerToken: useCustomerToken,
    );
  }

  Future<dynamic> _multipart({
    required String method,
    required String endpoint,
    required Map<String, String> fields,
    Map<String, String>? files,
    required bool useCustomerToken,
  }) async {
    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    final url = '$baseUrl$endpoint';
    final isPublic = _isPublicAuthEndpoint(endpoint);

    Future<dynamic> doUpload() async {
      final headers = <String, dynamic>{'Accept': 'application/json'};

      if (!isPublic) {
        final token = await _getToken(useCustomerToken: resolvedUseCustomer);
        _log(
          'DIO HEADERS endpoint=$endpoint useCustomer=$resolvedUseCustomer token=${_mask(token)}',
        );

        if (token == null || token.isEmpty) {
          throw ApiException(
            message: 'Sesi login sudah habis. Silakan login ulang.',
            statusCode: 401,
          );
        }

        final normalized = token.toLowerCase().startsWith('bearer ')
            ? token.substring(7).trim()
            : token.trim();
        headers['Authorization'] = 'Bearer $normalized';
      }

      final dioClient = dio.Dio(
        dio.BaseOptions(
          headers: headers,
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
        ),
      );

      final formData = dio.FormData();
      fields.forEach((k, v) => formData.fields.add(MapEntry(k, v)));

      if (files != null && files.isNotEmpty) {
        for (final entry in files.entries) {
          try {
            if (kIsWeb) {
              final res = await dioClient.get<List<int>>(
                entry.value,
                options: dio.Options(responseType: dio.ResponseType.bytes),
              );
              if ((res.statusCode ?? 0) >= 200 && (res.statusCode ?? 0) < 300) {
                formData.files.add(
                  MapEntry(
                    entry.key,
                    dio.MultipartFile.fromBytes(
                      res.data ?? <int>[],
                      filename: 'upload.bin',
                    ),
                  ),
                );
              }
            } else {
              final file = File(entry.value);
              if (await file.exists()) {
                formData.files.add(
                  MapEntry(
                    entry.key,
                    await dio.MultipartFile.fromFile(
                      entry.value,
                      filename: entry.value.split('/').last,
                    ),
                  ),
                );
              } else {
                throw ApiException(
                  message: 'File tidak ditemukan: ${entry.value}',
                );
              }
            }
          } catch (e) {
            _log('Skip file ${entry.key}: $e');
          }
        }
      }

      final resp = (method == 'PUT')
          ? await dioClient.put(
              url,
              data: formData,
              options: dio.Options(contentType: 'multipart/form-data'),
            )
          : await dioClient.post(
              url,
              data: formData,
              options: dio.Options(contentType: 'multipart/form-data'),
            );

      final status = resp.statusCode ?? 0;
      if (status >= 200 && status < 300) return resp.data;

      final msg = (resp.data is Map && (resp.data as Map)['message'] != null)
          ? (resp.data as Map)['message'].toString()
          : 'Upload failed';

      throw ApiException(message: msg, statusCode: status);
    }

    try {
      return await doUpload();
    } on ApiException catch (e) {
      if (e.statusCode != 401 || isPublic) rethrow;

      // ✅ stop refresh kalau refresh token kosong
      final refresh = await _getRefreshToken(
        useCustomerToken: resolvedUseCustomer,
      );
      if (refresh == null || refresh.trim().isEmpty) {
        _log('MULTIPART 401 but no refresh token -> CLEAR + STOP');
        await _clearSession(useCustomerToken: resolvedUseCustomer);
        throw ApiException(
          message: 'Sesi login sudah habis. Silakan login ulang.',
          statusCode: 401,
        );
      }

      _log('MULTIPART 401 endpoint=$endpoint -> TRY REFRESH');
      final ok = await _refreshAccessTokenOnce(
        useCustomerToken: resolvedUseCustomer,
      );

      if (!ok) {
        await _clearSession(useCustomerToken: resolvedUseCustomer);
        throw ApiException(
          message: 'Sesi login sudah habis. Silakan login ulang.',
          statusCode: 401,
        );
      }

      _log('MULTIPART RETRY endpoint=$endpoint after refresh');
      return await doUpload();
    } on dio.DioException catch (e) {
      final status = e.response?.statusCode;
      final msg =
          (e.response?.data is Map &&
              (e.response?.data as Map)['message'] != null)
          ? (e.response?.data as Map)['message'].toString()
          : (e.message ?? 'Upload error');

      if (status == 401 && !isPublic) {
        // ✅ stop refresh kalau refresh token kosong
        final refresh = await _getRefreshToken(
          useCustomerToken: resolvedUseCustomer,
        );
        if (refresh == null || refresh.trim().isEmpty) {
          _log('DIO 401 but no refresh token -> CLEAR + STOP');
          await _clearSession(useCustomerToken: resolvedUseCustomer);
          throw ApiException(
            message: 'Sesi login sudah habis. Silakan login ulang.',
            statusCode: 401,
          );
        }

        _log('DIO 401 endpoint=$endpoint -> TRY REFRESH msg=$msg');
        final ok = await _refreshAccessTokenOnce(
          useCustomerToken: resolvedUseCustomer,
        );

        if (ok) {
          _log('DIO RETRY endpoint=$endpoint after refresh');
          return await doUpload();
        }

        await _clearSession(useCustomerToken: resolvedUseCustomer);
        throw ApiException(
          message: 'Sesi login sudah habis. Silakan login ulang.',
          statusCode: 401,
        );
      }

      throw ApiException(message: 'Upload error: $msg', statusCode: status);
    }
  }

  // ===========================
  // WhatsApp helpers
  // ===========================
  Future<dynamic> sendWhatsAppMessage({
    required String number,
    required String message,
    bool useCustomerToken = true,
  }) async {
    // endpoint non-customer -> bisa fallback admin
    return post(
      '/bookings/send-whatsapp',
      useCustomerToken: useCustomerToken,
      body: {'number': number, 'message': message},
    );
  }

  Future<dynamic> sendWhatsAppQR({
    required String phoneNumber,
    required String qrData,
    String? eventName,
    bool useCustomerToken = true,
  }) async {
    final endpoint = '/bookings/send-qr-only';

    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    final body = {
      'phone_number': phoneNumber,
      'qr_data': qrData,
      if (eventName != null) 'event_name': eventName,
    };

    return _requestWithAutoRefresh(
      useCustomerToken: resolvedUseCustomer,
      endpoint: endpoint,
      request: () async {
        final headers = await _getHeaders(
          endpoint: endpoint,
          useCustomerToken: resolvedUseCustomer,
        );

        final response = await http
            .post(
              Uri.parse(whatsappQrUrl),
              headers: headers,
              body: jsonEncode(body),
            )
            .timeout(timeout);

        return _handleResponse(
          response,
          useCustomerToken: resolvedUseCustomer,
          endpoint: endpoint,
        );
      },
    );
  }
}
