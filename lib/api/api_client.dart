import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart' as dio;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// Custom Exception untuk error API
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException({required this.message, this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  final String baseUrl = const bool.fromEnvironment('dart.vm.product')
      ? "https://999a91720e59.ngrok-free.app" // produksi (Android / deploy)
      : "http://127.0.0.1:8000"; // mode development (Flutter web di PC)

  // IP address untuk emulator Android (10.0.2.2) vs localhost untuk web
  final String emulatorBaseUrl = const bool.fromEnvironment('dart.vm.product')
      ? "https://999a91720e59.ngrok-free.app" // production
      : "http://10.0.2.2:8000"; // Android emulator

  // URL WhatsApp melalui backend API (bukan langsung ke gateway)
  final String whatsappApiUrl = const bool.fromEnvironment('dart.vm.product')
      ? "https://999a91720e59.ngrok-free.app/bookings/send-whatsapp" // Production
      : "http://10.0.2.2:8000/bookings/send-whatsapp"; // Android emulator (10.0.2.2)
  final Duration timeout = const Duration(seconds: 30);

  // WhatsApp Gateway Status and QR URLs
  final String whatsappStatusUrl = const bool.fromEnvironment('dart.vm.product')
      ? "https://999a91720e59.ngrok-free.app/bookings/whatsapp-status" // Production
      : "https://999a91720e59.ngrok-free.app/bookings/whatsapp-status"; // Android emulator

  final String whatsappQrUrl = const bool.fromEnvironment('dart.vm.product')
      ? "https://999a91720e59.ngrok-free.app/bookings/send-qr-only" // Production
      : "https://999a91720e59.ngrok-free.app/bookings/send-qr-only"; // Android emulator

  // final _storage = const FlutterSecureStorage();

  Future<Map<String, String>> _getHeaders() async {
    // PERBAIKAN: Gunakan kunci 'auth_token' agar sama dengan di repository
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    // Check if customer token exists, prioritize customer token for booking operations
    final customerToken = prefs.getString('customer_auth_token');
    final authToken = customerToken ?? token;
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (authToken != null) 'Authorization': 'Bearer $authToken',
    };
  }

  // Method khusus untuk customer auth dengan token customer
  Future<Map<String, String>> _getCustomerHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('customer_auth_token');
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  dynamic _handleResponse(http.Response response) {
    try {
      final Map<String, dynamic> data = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return data;
      }

      // Handle nested error messages (like WhatsApp gateway errors)
      String errorMessage = 'Terjadi kesalahan';
      if (data['message'] is Map<String, dynamic>) {
        final nestedMessage = data['message'] as Map<String, dynamic>;
        errorMessage = nestedMessage['error'] ?? nestedMessage.toString();
      } else if (data['message'] is String) {
        errorMessage = data['message'];
      } else if (data['error'] is String) {
        errorMessage = data['error'];
      }

      throw ApiException(
        message: errorMessage,
        statusCode: response.statusCode,
      );
    } on FormatException {
      throw ApiException(
        message: 'Format respons tidak valid',
        statusCode: response.statusCode,
      );
    }
  }

  Future<dynamic> get(
    String endpoint, {
    Map<String, String>? queryParameters,
    bool useCustomerToken = false,
  }) async {
    try {
      Uri url = Uri.parse('$baseUrl$endpoint');
      if (queryParameters != null) {
        url = url.replace(queryParameters: queryParameters);
      }

      // Debug: Check which token is being used
      final headers = useCustomerToken
          ? await _getCustomerHeaders()
          : await _getHeaders();

      // Commented out debug prints to reduce console noise in web
      // print('ApiClient: GET $endpoint');
      // print('ApiClient: Using customer token: $useCustomerToken');
      // print(
      //   'ApiClient: Headers contain Authorization: ${headers.containsKey('Authorization')}',
      // );
      // if (headers.containsKey('Authorization')) {
      //   final token = headers['Authorization']!.replaceFirst('Bearer ', '');
      //   final isCustomerToken = token.startsWith(
      //     'eyJ',
      //   ); // JWT tokens start with eyJ
      //   print(
      //     'ApiClient: Token type: ${isCustomerToken ? 'Customer' : 'Admin'}',
      //   );
      //   print('ApiClient: Token preview: ${token.substring(0, 20)}...');
      //   print('ApiClient: Full token: $token');
      // } else {
      //   print('ApiClient: WARNING - No Authorization header found!');
      // }

      final response = await http.get(url, headers: headers).timeout(timeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  Future<dynamic> post(
    String endpoint, {
    required Map<String, dynamic> body,
  }) async {
    try {
      final url = Uri.parse('$baseUrl$endpoint');
      final response = await http
          .post(url, headers: await _getHeaders(), body: jsonEncode(body))
          .timeout(timeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  Future<dynamic> put(String endpoint, {Map<String, dynamic>? body}) async {
    try {
      final url = Uri.parse('$baseUrl$endpoint');
      final response = await http
          .put(
            url,
            headers: await _getHeaders(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(timeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  // FUNGSI BARU YANG PERLU ANDA TAMBAHKAN
  /// Mengirim request DELETE ke sebuah endpoint.
  Future<dynamic> delete(String endpoint) async {
    try {
      final url = Uri.parse('$baseUrl$endpoint');
      final response = await http
          .delete(url, headers: await _getHeaders())
          .timeout(timeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  /// Mengirim request POST dengan multipart/form-data untuk upload file menggunakan Dio.
  Future<dynamic> multipartPost(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, String>? files,
  }) async {
    try {
      final url = '$baseUrl$endpoint';
      // Get auth token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      // Create Dio instance with proper configuration
      final dioClient = dio.Dio();
      dioClient.options.headers = {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

      // Prepare form data
      final formData = dio.FormData();

      // Add fields
      fields.forEach((key, value) {
        formData.fields.add(MapEntry(key, value));
      });

      // Add files
      if (files != null) {
        for (var entry in files.entries) {
          try {
            if (kIsWeb) {
              // For web, we need to read the blob data
              final response = await dioClient.get(
                entry.value,
                options: dio.Options(responseType: dio.ResponseType.bytes),
              );
              if (response.statusCode == 200) {
                formData.files.add(
                  MapEntry(
                    entry.key,
                    dio.MultipartFile.fromBytes(
                      response.data,
                      filename:
                          'banner_image.${entry.value.contains("jpeg") || entry.value.contains("jpg") ? "jpg" : "png"}',
                    ),
                  ),
                );
              }
            } else {
              // For mobile, use file path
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
            // ignore: empty_catches
          } catch (e) {}
        }
      }

      final response = await dioClient.post(
        url,
        data: formData,
        options: dio.Options(contentType: 'multipart/form-data'),
      );
      // Handle Dio response
      if (response.statusCode! >= 200 && response.statusCode! < 300) {
        return response.data;
      } else {
        throw ApiException(
          message: response.data?['message'] ?? 'Upload failed',
          statusCode: response.statusCode,
        );
      }
    } on dio.DioException catch (e) {
      throw ApiException(
        message: 'Upload error: ${e.message}',
        statusCode: e.response?.statusCode,
      );
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  /// Mengirim request PUT dengan multipart/form-data untuk upload file menggunakan Dio.
  Future<dynamic> multipartPut(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, String>? files,
  }) async {
    try {
      final url = '$baseUrl$endpoint';
      // Get auth token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      // Create Dio instance with proper configuration
      final dioClient = dio.Dio();
      dioClient.options.headers = {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };
      // Prepare form data
      final formData = dio.FormData();

      // Add fields
      fields.forEach((key, value) {
        formData.fields.add(MapEntry(key, value));
      });

      // Add files
      if (files != null) {
        for (var entry in files.entries) {
          try {
            if (kIsWeb) {
              // For web, we need to read the blob data
              final response = await dioClient.get(
                entry.value,
                options: dio.Options(responseType: dio.ResponseType.bytes),
              );
              if (response.statusCode == 200) {
                formData.files.add(
                  MapEntry(
                    entry.key,
                    dio.MultipartFile.fromBytes(
                      response.data,
                      filename:
                          'banner_image.${entry.value.contains("jpeg") || entry.value.contains("jpg") ? "jpg" : "png"}',
                    ),
                  ),
                );
              }
            } else {
              // For mobile, use file path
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
            // ignore: empty_catches
          } catch (e) {}
        }
      }

      final response = await dioClient.put(
        url,
        data: formData,
        options: dio.Options(contentType: 'multipart/form-data'),
      );

      // Handle Dio response
      if (response.statusCode! >= 200 && response.statusCode! < 300) {
        return response.data;
      } else {
        throw ApiException(
          message: response.data?['message'] ?? 'Upload failed',
          statusCode: response.statusCode,
        );
      }
    } on dio.DioException catch (e) {
      throw ApiException(
        message: 'Upload error: ${e.message}',
        statusCode: e.response?.statusCode,
      );
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  /// Mengirim pesan WhatsApp melalui backend API
  Future<dynamic> sendWhatsAppMessage({
    required String number,
    required String message,
  }) async {
    try {
      // Gunakan baseUrl backend langsung untuk WhatsApp
      final whatsappUrl = Uri.parse('$baseUrl/bookings/send-whatsapp');

      // Headers untuk backend API
      final headers = await _getCustomerHeaders();
      final response = await http
          .post(
            whatsappUrl,
            headers: headers,
            body: jsonEncode({'number': number, 'message': message}),
          )
          .timeout(timeout);

      // Handle backend response
      try {
        final Map<String, dynamic> data = jsonDecode(response.body);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          // Check for backend success format: success + data.sent
          if (data['success'] == true && data['data']?['sent'] == true) {
            return data;
          }
          // Fallback to old format
          if (data['status'] == true || data['status'] == 'success') {
            return data;
          }
        }

        final errorMessage = data['message'] ?? 'Gagal mengirim pesan WhatsApp';
        throw ApiException(
          message: errorMessage,
          statusCode: response.statusCode,
        );
      } on FormatException {
        throw ApiException(
          message: 'Format respons WhatsApp API tidak valid',
          statusCode: response.statusCode,
        );
      }
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke backend server');
    } on TimeoutException {
      throw ApiException(
        message: 'Timeout mengirim pesan WhatsApp',
        statusCode: 408,
      );
    }
  }

  /// Check WhatsApp Gateway Status
  Future<dynamic> checkWhatsAppStatus() async {
    try {
      final statusUrl = Uri.parse(whatsappStatusUrl);
      final headers = await _getHeaders();
      final response = await http
          .get(statusUrl, headers: headers)
          .timeout(timeout);

      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke WhatsApp gateway');
    } on TimeoutException {
      throw ApiException(
        message: 'Timeout checking WhatsApp status',
        statusCode: 408,
      );
    }
  }

  /// Send QR Code via WhatsApp
  Future<dynamic> sendWhatsAppQR({
    required String phoneNumber,
    required String qrData,
    String? eventName,
  }) async {
    try {
      final qrUrl = Uri.parse(whatsappQrUrl);
      final headers = await _getHeaders();
      final body = {
        'phone_number': phoneNumber,
        'qr_data': qrData,
        if (eventName != null) 'event_name': eventName,
      };

      final response = await http
          .post(qrUrl, headers: headers, body: jsonEncode(body))
          .timeout(timeout);

      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke WhatsApp gateway');
    } on TimeoutException {
      throw ApiException(message: 'Timeout sending QR code', statusCode: 408);
    }
  }

  /// Get sales report from backend
  /// Uses new endpoints: /reports/daily or /reports/range
  Future<Uint8List> getSalesReport(Map<String, String> queryParameters) async {
    try {
      // Build URL based on report type
      final type = queryParameters['type'] ?? 'daily';
      final endpoint = type == 'daily' ? '/reports/daily' : '/reports/range';

      Uri url = Uri.parse('$baseUrl$endpoint');

      // Remove 'type' from query params since it's used for endpoint selection
      final cleanQueryParams = Map<String, String>.from(queryParameters);
      cleanQueryParams.remove('type');

      if (cleanQueryParams.isNotEmpty) {
        url = url.replace(queryParameters: cleanQueryParams);
      }

      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers).timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // For successful responses, return binary data directly
        // The new endpoints return files directly, not JSON
        return response.bodyBytes;
      } else if (response.statusCode == 401) {
        // Token expired - clear session and throw specific error
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('auth_token');
        await prefs.remove('user_data');
        throw ApiException(message: 'Token expired', statusCode: 401);
      } else {
        // Try to parse error message from response body
        try {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final errorMessage =
              decoded['message'] ?? 'Failed to get sales report';
          throw ApiException(
            message: errorMessage,
            statusCode: response.statusCode,
          );
        } catch (e) {
          // If can't parse JSON, use raw response
          throw ApiException(
            message: 'Failed to get sales report: ${response.body}',
            statusCode: response.statusCode,
          );
        }
      }
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  /// Get cashier daily report with shift summaries
  Future<dynamic> getCashierDailyReport(
    String date, {
    String format = 'json',
  }) async {
    try {
      final endpoint = '/reports/cashier-daily';
      final queryParameters = {'date': date, 'format': format};
      Uri url = Uri.parse('$baseUrl$endpoint');
      url = url.replace(queryParameters: queryParameters);

      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers).timeout(timeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }
}
