import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;
import 'package:funderland_indonesia/services/print_node_service.dart';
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
  final String baseUrl = "https://funderlandindonesia.com/api/v1";
  final String printnodeMiniBase = "https://funderlandindonesia.com";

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
  // FINANCE PIN TOKEN (in-memory only, TIDAK disimpan ke storage)
  // ===========================
  String? _financePinToken;

  void setFinancePinToken(String? token) {
    _financePinToken = token;
  }

  void clearFinancePinToken() {
    _financePinToken = null;
  }

  Future<Map<String, dynamic>> verifyFinancePin(String pin) async {
    final res = await post(
      '/finance-pin/verify',
      body: {'pin': pin},
      useCustomerToken: false,
    );
    dynamic data = res;
    if (res is Map && res['data'] != null) data = res['data'];

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      if (map['valid'] == true && map['pin_token'] != null) {
        _financePinToken = map['pin_token'].toString();
      }
      return map;
    }
    return {'valid': false};
  }

  // ======================================================
  // ✅ PUBLIC HELPER: multipart bytes (dipakai repository)
  // ======================================================
  Future<dynamic> multipartPostBytes(
    String endpoint, {
    required Map<String, String> fields,
    required String fileField,
    required Uint8List bytes,
    required String filename,
    bool useCustomerToken = false,
  }) async {
    return multipartPost(
      endpoint,
      fields: fields,
      useCustomerToken: useCustomerToken,
      files: {
        fileField: {'bytes': bytes, 'filename': filename},
      },
    );
  }

  Future<dynamic> multipartPutBytes(
    String endpoint, {
    required Map<String, String> fields,
    required String fileField,
    required Uint8List bytes,
    required String filename,
    bool useCustomerToken = false,
  }) async {
    return multipartPut(
      endpoint,
      fields: fields,
      useCustomerToken: useCustomerToken,
      files: {
        fileField: {'bytes': bytes, 'filename': filename},
      },
    );
  }

  // ===========================
  // ABSOLUTE URL HELPERS
  // ===========================
  Future<dynamic> getUrl(
    String fullUrl, {
    Map<String, dynamic>? queryParameters,
    bool withAuth = false,
    bool useCustomerToken = false,
  }) async {
    Uri url = Uri.parse(fullUrl);
    if (queryParameters != null && queryParameters.isNotEmpty) {
      url = url.replace(
        queryParameters: queryParameters.map(
          (k, v) => MapEntry(k, v.toString()),
        ),
      );
    }

    final endpointLabel = 'URL:$fullUrl';

    Future<dynamic> doReq() async {
      Map<String, String> headers = const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

      if (withAuth) {
        headers = await _getHeaders(
          endpoint: '/__external__',
          useCustomerToken: useCustomerToken,
        );
      }

      final response = await http.get(url, headers: headers).timeout(timeout);
      return _handleResponse(
        response,
        useCustomerToken: useCustomerToken,
        endpoint: endpointLabel,
      );
    }

    if (!withAuth) return doReq();

    return _requestWithAutoRefresh(
      useCustomerToken: useCustomerToken,
      endpoint: '/__external__',
      request: () async => await doReq(),
    );
  }

  Future<dynamic> postUrl(
    String fullUrl, {
    required Map<String, dynamic> body,
    bool withAuth = false,
    bool useCustomerToken = false,
  }) async {
    final url = Uri.parse(fullUrl);
    final endpointLabel = 'URL:$fullUrl';

    Future<dynamic> doReq() async {
      Map<String, String> headers = const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

      if (withAuth) {
        headers = await _getHeaders(
          endpoint: '/__external__',
          useCustomerToken: useCustomerToken,
        );
      }

      final response = await http
          .post(url, headers: headers, body: jsonEncode(body))
          .timeout(timeout);
      return _handleResponse(
        response,
        useCustomerToken: useCustomerToken,
        endpoint: endpointLabel,
      );
    }

    if (!withAuth) return doReq();

    return _requestWithAutoRefresh(
      useCustomerToken: useCustomerToken,
      endpoint: '/__external__',
      request: () async => await doReq(),
    );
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
    final locId = _pickLocationIdFromUserMap(user);
    if (locId != null && locId > 0) {
      await prefs.setInt('current_location_id', locId);
      await prefs.setInt('location_id', locId);
      await prefs.setInt('selected_location_id', locId);
    }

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

  int? _pickLocationIdFromUserMap(Map<String, dynamic> user) {
    int? asInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v > 0 ? v : null;
      if (v is num) return v.toInt() > 0 ? v.toInt() : null;
      final n = int.tryParse(v.toString());
      return (n != null && n > 0) ? n : null;
    }

    // coba beberapa kemungkinan key
    final direct =
        asInt(user['current_location_id']) ??
        asInt(user['location_id']) ??
        asInt(user['currentLocationId']) ??
        asInt(user['locationId']);

    if (direct != null) return direct;

    // nested kemungkinan
    final curLoc = user['currentLocation'];
    if (curLoc is Map) {
      final id = asInt(curLoc['id']);
      if (id != null) return id;
    }

    final loc = user['location'];
    if (loc is Map) {
      final id = asInt(loc['id']);
      if (id != null) return id;
    }

    return null;
  }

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
  // ✅ SAFE /me
  // ===========================
  Future<bool> hasToken({bool useCustomerToken = false}) async {
    final t = await _getToken(useCustomerToken: useCustomerToken);
    return t != null && t.trim().isNotEmpty;
  }

  Future<Map<String, dynamic>?> safeGetMe({
    bool useCustomerToken = false,
  }) async {
    if (!await hasToken(useCustomerToken: useCustomerToken)) {
      return null;
    }

    final endpoint = useCustomerToken ? '/customer/auth/me' : '/auth/me';

    try {
      final res = await get(endpoint, useCustomerToken: useCustomerToken);

      // Handle response - API returns { "success": true, "data": {...} }
      if (res is Map) {
        final r = Map<String, dynamic>.from(res);
        final success = r['success'];
        final data = r['data'];

        if (success == true && data is Map) {
          return Map<String, dynamic>.from(data);
        }
        if (data is Map) return Map<String, dynamic>.from(data);

        if (r.containsKey('id')) return r;
      }

      return null;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _clearSession(useCustomerToken: useCustomerToken);
        return null;
      }
      rethrow;
    }
  }

  // ===========================
  // ENDPOINT HELPERS
  // ===========================
  String _normalizeEndpoint(String endpoint) {
    final e = endpoint.trim();
    if (e.isEmpty) return '/';
    return e.startsWith('/') ? e : '/$e';
  }

  // ===========================
  // ENDPOINT RULES
  // ===========================
  bool _isPublicAuthEndpoint(String endpoint) {
    // ✅ resolve-token harus di luar, sebelum semua kondisi lain
    if (endpoint.startsWith('/events/resolve-token')) return true;

    if (endpoint.startsWith('/auth/login') ||
        endpoint.startsWith('/auth/register') ||
        endpoint.startsWith('/auth/register-customer') ||
        endpoint.startsWith('/auth/refresh') ||
        endpoint.startsWith('/auth/forgot-password') ||
        endpoint.startsWith('/auth/reset-password')) {
      return true;
    }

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

  /// ✅ FIX BENERAN:
  /// - Kalau diminta customer tapi token customer kosong, fallback ke admin kalau ada
  /// - Kalau diminta admin tapi token admin kosong, fallback ke customer kalau ada
  Future<bool> _resolveUseCustomerToken({
    required String endpoint,
    required bool requestedUseCustomer,
  }) async {
    if (endpoint.startsWith('/auth')) return false;
    if (_isPublicAuthEndpoint(endpoint)) return false;
    if (endpoint.startsWith('/customer/auth')) return true;
    if (endpoint.startsWith('/customer')) return true;

    final requestedToken = await _getToken(
      useCustomerToken: requestedUseCustomer,
    );

    debugPrint(
      '[ApiClient] _resolveUseCustomerToken endpoint=$endpoint '
      'requestedUseCustomer=$requestedUseCustomer '
      'tokenFound=${requestedToken != null && requestedToken.isNotEmpty}',
    );

    // ✅ HAPUS fallback silang — jangan pernah kirim token yang salah
    // Kalau token tidak ada, biarkan _getHeaders throw 401 yang jelas
    return requestedUseCustomer;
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

    // ✅ Debug log
    debugPrint(
      '[ApiClient] _getHeaders endpoint=$endpoint '
      'useCustomerToken=$useCustomerToken '
      'token=${token == null ? "NULL" : "${token.substring(0, token.length.clamp(0, 15))}..."}',
    );

    if (token == null || token.isEmpty) {
      throw ApiException(
        message: useCustomerToken
            ? 'Customer belum login. Silakan login customer.'
            : 'Sesi admin sudah habis. Silakan login ulang. (endpoint: $endpoint)',
        statusCode: 401,
      );
    }

    final normalized = token.toLowerCase().startsWith('bearer ')
        ? token.substring(7).trim()
        : token.trim();

    headers['Authorization'] = 'Bearer $normalized';
    return headers;
  }

  String _pickErrorMessage(Map<String, dynamic> decoded) {
    final msg = decoded['message'];
    if (msg is String && msg.trim().isNotEmpty) return msg.trim();

    if (msg is Map) {
      final err = msg['error'];
      if (err != null && err.toString().trim().isNotEmpty) {
        return err.toString();
      }
      return msg.toString();
    }

    final err2 = decoded['error'];
    if (err2 is String && err2.trim().isNotEmpty) return err2.trim();

    final detail = decoded['detail'];
    if (detail is String && detail.trim().isNotEmpty) return detail.trim();

    final errors = decoded['errors'];
    if (errors != null) return errors.toString();

    return '';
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

    // ✅ Guard: server balik JSON String seperti "user:list" bukan object
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded is String) {
        throw ApiException(
          message:
              'Server mengirim JSON String, bukan object: "$decoded"\nEndpoint: $endpoint',
          statusCode: response.statusCode,
        );
      }
      return decoded;
    }

    String errorMessage = 'HTTP ${response.statusCode}';

    // ✅ BEDAKAN 401 vs 403
    if (response.statusCode == 401) {
      // Token expired / invalid - akan di-handle oleh _requestWithAutoRefresh
      // untuk logout
      final picked = _pickErrorMessage(decoded);
      throw ApiException(
        message: picked.isNotEmpty
            ? picked
            : 'Sesi login sudah habis. Silakan login ulang.',
        statusCode: 401,
      );
    }

    if (response.statusCode == 403) {
      // Permission denied - JANGAN logout user
      final picked = _pickErrorMessage(decoded);
      throw ApiException(
        message: picked.isNotEmpty
            ? picked
            : 'Anda tidak memiliki izin untuk aksi ini.',
        statusCode: 403,
      );
    }

    if (decoded is Map<String, dynamic>) {
      final picked = _pickErrorMessage(decoded);
      if (picked.isNotEmpty) {
        errorMessage = picked;
      } else {
        errorMessage =
            'HTTP ${response.statusCode} (${decoded.keys.join(", ")})';
      }
    } else {
      errorMessage = 'HTTP ${response.statusCode}: ${decoded.toString()}';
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
    if (_isRefreshing) {
      return await (_refreshCompleter?.future ?? Future.value(false));
    }

    _isRefreshing = true;
    _refreshCompleter = Completer<bool>();

    try {
      final refreshToken = await _getRefreshToken(
        useCustomerToken: useCustomerToken,
      );

      if (refreshToken == null || refreshToken.isEmpty) {
        _refreshCompleter!.complete(false);
        return false;
      }

      final endpoint = useCustomerToken
          ? '/customer/auth/refresh'
          : '/auth/refresh';
      final url = Uri.parse('$baseUrl$endpoint');

      final payload = {'refresh_token': refreshToken};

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

      if (res.statusCode < 200 || res.statusCode >= 300) {
        _refreshCompleter!.complete(false);
        return false;
      }

      dynamic decoded;
      try {
        decoded = jsonDecode(res.body);
      } catch (e) {
        _refreshCompleter!.complete(false);
        return false;
      }

      if (decoded is! Map<String, dynamic>) {
        _refreshCompleter!.complete(false);
        return false;
      }

      Map<String, dynamic>? data;
      if (decoded['data'] is Map<String, dynamic>) {
        data = decoded['data'] as Map<String, dynamic>;
      }

      final newAccess = (data != null ? _pickTokenFromMap(data) : '').isNotEmpty
          ? _pickTokenFromMap(data!)
          : _pickTokenFromMap(decoded);

      final newRefresh =
          (data != null ? _pickRefreshFromMap(data) : '').isNotEmpty
          ? _pickRefreshFromMap(data!)
          : _pickRefreshFromMap(decoded);

      if (newAccess.isEmpty) {
        _refreshCompleter!.complete(false);
        return false;
      }

      await _setTokens(
        useCustomerToken: useCustomerToken,
        accessToken: newAccess,
        refreshToken: newRefresh.isNotEmpty ? newRefresh : null,
      );

      await _getToken(useCustomerToken: useCustomerToken);

      _refreshCompleter!.complete(true);
      return true;
    } catch (e) {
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
      // ✅ 403: Permission denied - JANGAN logout, langsung lempar error
      if (e.statusCode == 403) {
        rethrow;
      }

      // ✅ 401: Token expired / invalid
      if (e.statusCode != 401) rethrow;
      if (_isPublicAuthEndpoint(endpoint)) rethrow;

      final refresh = await _getRefreshToken(
        useCustomerToken: useCustomerToken,
      );
      if (refresh == null || refresh.trim().isEmpty) {
        await _clearSession(useCustomerToken: useCustomerToken);
        throw ApiException(
          message: 'Sesi login sudah habis. Silakan login ulang.',
          statusCode: 401,
        );
      }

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

      return await request();
    }
  }

  // ===========================
  // HTTP METHODS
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
        final ep = _normalizeEndpoint(endpoint);
        Uri url = Uri.parse('$baseUrl$ep');
        if (queryParameters != null && queryParameters.isNotEmpty) {
          url = url.replace(
            queryParameters: queryParameters.map(
              (k, v) => MapEntry(k, v.toString()),
            ),
          );
        }

        final headers = await _getHeaders(
          endpoint: ep,
          useCustomerToken: resolvedUseCustomer,
        );

        final response = await http.get(url, headers: headers).timeout(timeout);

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
        final ep = _normalizeEndpoint(endpoint);
        final url = Uri.parse('$baseUrl$ep');
        final headers = await _getHeaders(
          endpoint: ep,
          useCustomerToken: resolvedUseCustomer,
        );

        final response = await http
            .post(url, headers: headers, body: jsonEncode(body))
            .timeout(timeout);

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
        final ep = _normalizeEndpoint(endpoint);
        final url = Uri.parse('$baseUrl$ep');
        final headers = await _getHeaders(
          endpoint: ep,
          useCustomerToken: resolvedUseCustomer,
        );

        final response = await http
            .put(
              url,
              headers: headers,
              body: body != null ? jsonEncode(body) : null,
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
        final ep = _normalizeEndpoint(endpoint);
        final url = Uri.parse('$baseUrl$ep');
        final headers = await _getHeaders(
          endpoint: ep,
          useCustomerToken: resolvedUseCustomer,
        );

        final response = await http
            .patch(
              url,
              headers: headers,
              body: body != null ? jsonEncode(body) : null,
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
        final ep = _normalizeEndpoint(endpoint);
        final url = Uri.parse('$baseUrl$ep');
        final headers = await _getHeaders(
          endpoint: ep,
          useCustomerToken: resolvedUseCustomer,
        );

        final response = await http
            .delete(url, headers: headers)
            .timeout(timeout);

        return _handleResponse(
          response,
          useCustomerToken: resolvedUseCustomer,
          endpoint: endpoint,
        );
      },
    );
  }

  // ===========================
  // MULTIPART (Dio) - WEB SAFE
  //
  // files:
  // - dio.MultipartFile (langsung)
  // - Uint8List / List<int> (bytes)
  // - Map {bytes, filename}
  // - String URL (web: GET bytes)
  // ===========================
  Future<dynamic> multipartPost(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, dynamic>? files,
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
    Map<String, dynamic>? files,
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
    Map<String, dynamic>? files,
    required bool useCustomerToken,
  }) async {
    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    final url = '$baseUrl$endpoint';
    final isPublic = _isPublicAuthEndpoint(endpoint);

    String _guessFilenameFromUrl(String url) {
      try {
        final u = Uri.parse(url);
        final seg = u.pathSegments.isNotEmpty ? u.pathSegments.last : 'upload';
        if (seg.trim().isEmpty) return 'upload.bin';
        return seg;
      } catch (_) {
        return 'upload.bin';
      }
    }

    Future<dio.MultipartFile?> _toMultipartFile(
      dio.Dio dioClient,
      String fieldName,
      dynamic value,
    ) async {
      try {
        if (value == null) return null;

        if (value is dio.MultipartFile) return value;

        // bytes direct
        if (value is Uint8List) {
          return dio.MultipartFile.fromBytes(value, filename: 'upload.bin');
        }
        if (value is List<int>) {
          return dio.MultipartFile.fromBytes(value, filename: 'upload.bin');
        }

        // Map descriptor: {bytes, filename}
        if (value is Map) {
          final bytes = value['bytes'];
          final filename = (value['filename'] ?? 'upload.bin').toString();

          if (bytes is Uint8List) {
            return dio.MultipartFile.fromBytes(bytes, filename: filename);
          }
          if (bytes is List<int>) {
            return dio.MultipartFile.fromBytes(bytes, filename: filename);
          }
        }

        // URL string
        if (value is String) {
          final s = value.trim();
          if (s.isEmpty) return null;

          final res = await dioClient.get<List<int>>(
            s,
            options: dio.Options(responseType: dio.ResponseType.bytes),
          );
          final status = res.statusCode ?? 0;
          if (status >= 200 && status < 300) {
            return dio.MultipartFile.fromBytes(
              res.data ?? <int>[],
              filename: _guessFilenameFromUrl(s),
            );
          }
          return null;
        }

        return null;
      } catch (e) {
        return null;
      }
    }

    Future<dynamic> doUpload() async {
      final headers = <String, dynamic>{'Accept': 'application/json'};

      if (!isPublic) {
        final token = await _getToken(useCustomerToken: resolvedUseCustomer);
        if (token == null || token.isEmpty) {
          throw ApiException(
            message: useCustomerToken
                ? 'Customer belum login. Silakan login customer.'
                : 'Sesi login sudah habis. Silakan login ulang.',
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
          final mf = await _toMultipartFile(dioClient, entry.key, entry.value);
          if (mf != null) formData.files.add(MapEntry(entry.key, mf));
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

      final refresh = await _getRefreshToken(
        useCustomerToken: resolvedUseCustomer,
      );
      if (refresh == null || refresh.trim().isEmpty) {
        await _clearSession(useCustomerToken: resolvedUseCustomer);
        throw ApiException(
          message: 'Sesi login sudah habis. Silakan login ulang.',
          statusCode: 401,
        );
      }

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

      return await doUpload();
    } on dio.DioException catch (e) {
      final status = e.response?.statusCode;
      final msg =
          (e.response?.data is Map &&
              (e.response?.data as Map)['message'] != null)
          ? (e.response?.data as Map)['message'].toString()
          : (e.message ?? 'Upload error');

      if (status == 401 && !isPublic) {
        final refresh = await _getRefreshToken(
          useCustomerToken: resolvedUseCustomer,
        );
        if (refresh == null || refresh.trim().isEmpty) {
          await _clearSession(useCustomerToken: resolvedUseCustomer);
          throw ApiException(
            message: 'Sesi login sudah habis. Silakan login ulang.',
            statusCode: 401,
          );
        }

        final ok = await _refreshAccessTokenOnce(
          useCustomerToken: resolvedUseCustomer,
        );

        if (ok) {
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
    return post(
      '/bookings/send-whatsapp',
      useCustomerToken: useCustomerToken,
      body: {'number': number, 'message': message},
    );
  }

  /// ✅ Send WhatsApp message with QR code image (base64)
  /// For ticket notifications: used, already used, expired
  Future<dynamic> sendWhatsAppWithQR({
    required String phoneNumber,
    required String message,
    required String qrBase64, // Base64 QR code image
    String? caption,
    bool useCustomerToken = false,
  }) async {
    const endpoint = '/bookings/send-whatsapp-qr';

    return post(
      endpoint,
      useCustomerToken: useCustomerToken,
      body: {
        'phone_number': phoneNumber,
        'message': message,
        'qr_image': qrBase64,
        if (caption != null) 'caption': caption,
      },
    );
  }

  /// ✅ Send ticket used notification with QR code
  Future<dynamic> sendTicketUsedNotification({
    required String phoneNumber,
    required String qrCode,
    required String qrBase64,
    required String usedAt,
    bool useCustomerToken = false,
  }) async {
    const endpoint = '/tickets/notify-used';

    return post(
      endpoint,
      useCustomerToken: useCustomerToken,
      body: {
        'phone_number': phoneNumber,
        'qr_code': qrCode,
        'qr_image': qrBase64,
        'used_at': usedAt,
      },
    );
  }

  /// ✅ Send ticket already used notification with QR code
  Future<dynamic> sendTicketAlreadyUsedNotification({
    required String phoneNumber,
    required String qrCode,
    required String qrBase64,
    required String usedAt,
    bool useCustomerToken = false,
  }) async {
    const endpoint = '/tickets/notify-already-used';

    return post(
      endpoint,
      useCustomerToken: useCustomerToken,
      body: {
        'phone_number': phoneNumber,
        'qr_code': qrCode,
        'qr_image': qrBase64,
        'used_at': usedAt,
      },
    );
  }

  /// ✅ Send ticket expired notification with QR code
  Future<dynamic> sendTicketExpiredNotification({
    required String phoneNumber,
    required String qrCode,
    required String qrBase64,
    required String eventName,
    bool useCustomerToken = false,
  }) async {
    const endpoint = '/tickets/notify-expired';

    return post(
      endpoint,
      useCustomerToken: useCustomerToken,
      body: {
        'phone_number': phoneNumber,
        'qr_code': qrCode,
        'qr_image': qrBase64,
        'event_name': eventName,
      },
    );
  }

  Future<dynamic> sendWhatsAppQR({
    required String phoneNumber,
    required String qrData,
    required String eventName,
    bool useCustomerToken = true, // terserah kamu mau butuh auth atau tidak
  }) async {
    const endpoint = '/bookings/send-qr-payload';

    return post(
      endpoint,
      useCustomerToken: useCustomerToken,
      body: {
        'phone_number': phoneNumber,
        'qr_data': qrData,
        'event_name': eventName,
      },
    );
  }

  Future<dynamic> sendWhatsAppQrOnly({
    String? orderId,
    String? bookingId,
    bool useCustomerToken = false,
  }) async {
    const endpoint = '/bookings/send-qr-only';

    final body = <String, dynamic>{};
    if (orderId != null && orderId.trim().isNotEmpty) {
      body['order_id'] = orderId.trim();
    }
    if (bookingId != null && bookingId.trim().isNotEmpty) {
      body['booking_id'] = bookingId.trim();
    }

    return post(endpoint, useCustomerToken: useCustomerToken, body: body);
  }

  // ===========================
  // WhatsApp SuperAdmin (via backend proxy)
  // ===========================
  Future<Map<String, dynamic>> waAdminStatus() async {
    final res = await get('/whatsapp/status', useCustomerToken: false);
    return (res is Map<String, dynamic>) ? res : <String, dynamic>{'raw': res};
  }

  Future<Map<String, dynamic>> waAdminQr() async {
    final res = await get('/whatsapp/qr', useCustomerToken: false);
    return (res is Map<String, dynamic>) ? res : <String, dynamic>{'raw': res};
  }

  Future<Map<String, dynamic>> waAdminLogout() async {
    final res = await post(
      '/whatsapp/logout',
      body: {},
      useCustomerToken: false,
    );
    return (res is Map<String, dynamic>) ? res : <String, dynamic>{'raw': res};
  }

  Future<Map<String, dynamic>> midtransWebhookNotification({
    required String orderId,
    required String transactionStatus,
    required String paymentType,
    required String grossAmount,
    String? fraudStatus,
  }) async {
    final endpoint = '/bookings/payment/notification';

    final body = <String, dynamic>{
      'order_id': orderId,
      'transaction_status': transactionStatus,
      'payment_type': paymentType,
      'gross_amount': grossAmount,
      if (fraudStatus != null) 'fraud_status': fraudStatus,
    };

    return await post(endpoint, body: body, useCustomerToken: false);
  }

  // ===========================
  // Midtrans Sync (PUBLIC - with optional auth)
  // ===========================
  Future<Map<String, dynamic>> midtransSyncPublic(
    String orderId, {
    bool useCustomerToken = false,
  }) async {
    final url = "$baseUrl/bookings/payment/sync";

    // Get auth headers for this request
    final headers = await _getHeaders(
      endpoint: '/bookings/payment/sync',
      useCustomerToken: useCustomerToken,
    );

    final res = await http
        .post(
          Uri.parse(url),
          headers: headers,
          body: jsonEncode({'order_id': orderId}),
        )
        .timeout(timeout);

    final decoded = _handleResponse(
      res,
      useCustomerToken: useCustomerToken,
      endpoint: '/bookings/payment/sync',
    );

    return (decoded is Map<String, dynamic>)
        ? decoded
        : <String, dynamic>{'raw': decoded};
  }

  Future<Map<String, dynamic>> checkTicketStatus({
    required String key,
    required String code,
    required String gate,
  }) async {
    final url = "$baseUrl/ticket";

    final res = await http
        .get(
          Uri.parse(
            url,
          ).replace(queryParameters: {'key': key, 'code': code, 'gate': gate}),
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
        )
        .timeout(timeout);

    final decoded = _handleResponse(
      res,
      useCustomerToken: false,
      endpoint: '/ticket (GET)',
    );

    return (decoded is Map<String, dynamic>)
        ? decoded
        : <String, dynamic>{'raw': decoded};
  }

  Future<Map<String, dynamic>> useTicket({
    required String key,
    required String code,
    required String gate,
  }) async {
    const endpoint = '/ticket';

    final res = await post(
      endpoint,
      useCustomerToken: false,
      body: {'key': key, 'code': code, 'gate': gate},
    );

    return (res is Map<String, dynamic>) ? res : <String, dynamic>{'raw': res};
  }

  Future<Map<String, dynamic>> notifyExpiredTickets() async {
    const endpoint = '/tickets/notify-expired';

    final res = await post(endpoint, useCustomerToken: false, body: {});

    return (res is Map<String, dynamic>) ? res : <String, dynamic>{'raw': res};
  }

  Future<Map<String, dynamic>> getBookingByQr({
    required String apiKey,
    required String qrCode,
  }) async {
    const endpoint = '/bookings/check';
    return await get(
      endpoint,
      queryParameters: {'api_key': apiKey, 'qr_code': qrCode},
      useCustomerToken: false,
    );
  }

  // ===========================
  // DOWNLOAD BYTES (for reports)
  // ===========================
  Future<Uint8List> getBytes(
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
        final ep = _normalizeEndpoint(endpoint);
        Uri url = Uri.parse('$baseUrl$ep');
        if (queryParameters != null && queryParameters.isNotEmpty) {
          url = url.replace(
            queryParameters: queryParameters.map(
              (k, v) => MapEntry(k, v.toString()),
            ),
          );
        }

        final headers = await _getHeaders(
          endpoint: ep,
          useCustomerToken: resolvedUseCustomer,
        );
        // Override accept header for binary response
        headers['Accept'] =
            'application/pdf, application/vnd.openxmlformats-officedocument.spreadsheetml.sheet, */*';
        if (_financePinToken != null && _financePinToken!.isNotEmpty) {
          headers['X-Finance-Pin-Token'] = _financePinToken!;
        }

        final response = await http.get(url, headers: headers).timeout(timeout);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          return response.bodyBytes;
        }

        // Handle error response
        return _handleResponse(
          response,
          useCustomerToken: resolvedUseCustomer,
          endpoint: endpoint,
        );
      },
    );
  }

  // ===========================
  // DOWNLOAD WITH PROGRESS (for large files)
  // ===========================
  /// Download file with progress tracking
  /// [onProgress] callback: (receivedBytes, totalBytes, speedInBytesPerSecond)
  Future<Uint8List> downloadWithProgress(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
    bool useCustomerToken = false,
    void Function(int received, int total, double speedBytesPerSec)? onProgress,
  }) async {
    final resolvedUseCustomer = await _resolveUseCustomerToken(
      endpoint: endpoint,
      requestedUseCustomer: useCustomerToken,
    );

    final ep = _normalizeEndpoint(endpoint);
    Uri url = Uri.parse('$baseUrl$ep');
    if (queryParameters != null && queryParameters.isNotEmpty) {
      url = url.replace(
        queryParameters: queryParameters.map(
          (k, v) => MapEntry(k, v.toString()),
        ),
      );
    }

    final headers = await _getHeaders(
      endpoint: ep,
      useCustomerToken: resolvedUseCustomer,
    );
    headers['Accept'] =
        'application/pdf, application/vnd.openxmlformats-officedocument.spreadsheetml.sheet, */*';
    if (_financePinToken != null && _financePinToken!.isNotEmpty) {
      headers['X-Finance-Pin-Token'] = _financePinToken!;
    }

    // Use Dio for progress tracking
    final dioClient = dio.Dio(
      dio.BaseOptions(
        headers: headers,
        connectTimeout: const Duration(minutes: 10),
        receiveTimeout: const Duration(minutes: 10),
        sendTimeout: const Duration(minutes: 10),
      ),
    );

    final stopwatch = Stopwatch()..start();
    int lastElapsed = 0;
    int lastReceived = 0;

    final response = await dioClient.get<List<int>>(
      url.toString(),
      options: dio.Options(responseType: dio.ResponseType.bytes),
      onReceiveProgress: (received, total) {
        if (onProgress != null && total > 0) {
          final elapsed = stopwatch.elapsedMilliseconds;

          // Calculate speed (bytes per second)
          double speed = 0;
          if (elapsed > 0 && received > lastReceived) {
            // Use average speed over the last interval
            final timeDiff = elapsed - lastElapsed;
            if (timeDiff > 0) {
              final bytesDiff = received - lastReceived;
              speed = (bytesDiff / timeDiff) * 1000; // bytes per second
            }
          }

          lastElapsed = elapsed;
          lastReceived = received;

          onProgress(received, total, speed);
        }
      },
    );

    stopwatch.stop();

    if (response.statusCode == 200 && response.data != null) {
      return Uint8List.fromList(response.data!);
    }

    throw ApiException(
      message: 'Download failed with status ${response.statusCode}',
      statusCode: response.statusCode,
    );
  }
}
