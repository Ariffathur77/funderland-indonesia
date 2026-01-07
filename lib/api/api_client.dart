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
  final String baseUrl = "https://796f2a53b55f.ngrok-free.app";

  // (ini redundant, tapi aku biarin supaya tidak merusak kode yang sudah ada)
  final String emulatorBaseUrl = "https://796f2a53b55f.ngrok-free.app";

  final Duration timeout = const Duration(seconds: 30);

  // URL WhatsApp (backend)
  final String whatsappApiUrl =
      "https://796f2a53b55f.ngrok-free.app/bookings/send-whatsapp";

  final String whatsappQrUrl =
      "https://796f2a53b55f.ngrok-free.app/bookings/send-qr-only";

  // ===========================================================================
  // HEADERS
  // ===========================================================================
  Future<Map<String, String>> _getHeaders({
    bool useCustomerToken = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // staff/admin token
    final staffToken = prefs.getString('auth_token');

    // customer token
    final customerToken = prefs.getString('customer_auth_token');

    final token = useCustomerToken ? customerToken : staffToken;

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  // ===========================================================================
  // RESPONSE HANDLER (lebih robust)
  // ===========================================================================
  dynamic _handleResponse(http.Response response) {
    // kalau server balikin non-JSON (misal ngrok HTML), jangan crash
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      // non-json
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.body; // bisa string / html tapi success
      }
      throw ApiException(
        message:
            'Server mengirim respons non-JSON (status ${response.statusCode})',
        statusCode: response.statusCode,
      );
    }

    // decoded JSON
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    // Handle nested error messages
    String errorMessage = 'Terjadi kesalahan';
    if (decoded is Map<String, dynamic>) {
      final data = decoded;

      if (data['message'] is Map<String, dynamic>) {
        final nested = data['message'] as Map<String, dynamic>;
        errorMessage = nested['error']?.toString() ?? nested.toString();
      } else if (data['message'] is String) {
        errorMessage = data['message'];
      } else if (data['error'] is String) {
        errorMessage = data['error'];
      } else {
        errorMessage = 'HTTP ${response.statusCode}';
      }
    } else {
      errorMessage = 'HTTP ${response.statusCode}';
    }

    throw ApiException(message: errorMessage, statusCode: response.statusCode);
  }

  // ===========================================================================
  // HTTP METHODS (FIX: post/put/delete support customer token)
  // ===========================================================================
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

      final headers = await _getHeaders(useCustomerToken: useCustomerToken);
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
    bool useCustomerToken = false,
  }) async {
    try {
      final url = Uri.parse('$baseUrl$endpoint');
      final headers = await _getHeaders(useCustomerToken: useCustomerToken);

      final response = await http
          .post(url, headers: headers, body: jsonEncode(body))
          .timeout(timeout);

      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  Future<dynamic> put(
    String endpoint, {
    Map<String, dynamic>? body,
    bool useCustomerToken = false,
  }) async {
    try {
      final url = Uri.parse('$baseUrl$endpoint');
      final headers = await _getHeaders(useCustomerToken: useCustomerToken);

      final response = await http
          .put(
            url,
            headers: headers,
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

  /// Mengirim request DELETE ke sebuah endpoint.
  Future<dynamic> delete(
    String endpoint, {
    bool useCustomerToken = false,
  }) async {
    try {
      final url = Uri.parse('$baseUrl$endpoint');
      final headers = await _getHeaders(useCustomerToken: useCustomerToken);

      final response = await http
          .delete(url, headers: headers)
          .timeout(timeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  // ===========================================================================
  // MULTIPART (Dio) - tetap staff token default, tapi bisa customer juga
  // ===========================================================================
  Future<dynamic> multipartPost(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, String>? files,
    bool useCustomerToken = false,
  }) async {
    try {
      final url = '$baseUrl$endpoint';
      final prefs = await SharedPreferences.getInstance();

      final token = useCustomerToken
          ? prefs.getString('customer_auth_token')
          : prefs.getString('auth_token');

      final dioClient = dio.Dio();
      dioClient.options.headers = {
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

      final formData = dio.FormData();

      fields.forEach((key, value) {
        formData.fields.add(MapEntry(key, value));
      });

      if (files != null) {
        for (var entry in files.entries) {
          try {
            if (kIsWeb) {
              final res = await dioClient.get(
                entry.value,
                options: dio.Options(responseType: dio.ResponseType.bytes),
              );
              if (res.statusCode == 200) {
                formData.files.add(
                  MapEntry(
                    entry.key,
                    dio.MultipartFile.fromBytes(
                      res.data,
                      filename:
                          'upload.${entry.value.contains("jpeg") || entry.value.contains("jpg") ? "jpg" : "png"}',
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
          } catch (_) {
            // skip file gagal
          }
        }
      }

      final response = await dioClient.post(
        url,
        data: formData,
        options: dio.Options(contentType: 'multipart/form-data'),
      );

      if ((response.statusCode ?? 0) >= 200 &&
          (response.statusCode ?? 0) < 300) {
        return response.data;
      }

      final msg =
          (response.data is Map && (response.data as Map)['message'] != null)
          ? (response.data as Map)['message'].toString()
          : 'Upload failed';

      throw ApiException(message: msg, statusCode: response.statusCode);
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

  Future<dynamic> multipartPut(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, String>? files,
    bool useCustomerToken = false,
  }) async {
    try {
      final url = '$baseUrl$endpoint';
      final prefs = await SharedPreferences.getInstance();

      final token = useCustomerToken
          ? prefs.getString('customer_auth_token')
          : prefs.getString('auth_token');

      final dioClient = dio.Dio();
      dioClient.options.headers = {
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

      final formData = dio.FormData();

      fields.forEach((key, value) {
        formData.fields.add(MapEntry(key, value));
      });

      if (files != null) {
        for (var entry in files.entries) {
          try {
            if (kIsWeb) {
              final res = await dioClient.get(
                entry.value,
                options: dio.Options(responseType: dio.ResponseType.bytes),
              );
              if (res.statusCode == 200) {
                formData.files.add(
                  MapEntry(
                    entry.key,
                    dio.MultipartFile.fromBytes(
                      res.data,
                      filename:
                          'upload.${entry.value.contains("jpeg") || entry.value.contains("jpg") ? "jpg" : "png"}',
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
          } catch (_) {
            // skip file gagal
          }
        }
      }

      final response = await dioClient.put(
        url,
        data: formData,
        options: dio.Options(contentType: 'multipart/form-data'),
      );

      if ((response.statusCode ?? 0) >= 200 &&
          (response.statusCode ?? 0) < 300) {
        return response.data;
      }

      final msg =
          (response.data is Map && (response.data as Map)['message'] != null)
          ? (response.data as Map)['message'].toString()
          : 'Upload failed';

      throw ApiException(message: msg, statusCode: response.statusCode);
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

  // ===========================================================================
  // WHATSAPP HELPERS
  // ===========================================================================
  Future<dynamic> sendWhatsAppMessage({
    required String number,
    required String message,
    bool useCustomerToken =
        true, // default customer, karena biasanya customer yang kirim
  }) async {
    try {
      final whatsappUrl = Uri.parse('$baseUrl/bookings/send-whatsapp');
      final headers = await _getHeaders(useCustomerToken: useCustomerToken);

      final response = await http
          .post(
            whatsappUrl,
            headers: headers,
            body: jsonEncode({'number': number, 'message': message}),
          )
          .timeout(timeout);

      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke backend server');
    } on TimeoutException {
      throw ApiException(
        message: 'Timeout mengirim pesan WhatsApp',
        statusCode: 408,
      );
    }
  }

  Future<dynamic> sendWhatsAppQR({
    required String phoneNumber,
    required String qrData,
    String? eventName,
    bool useCustomerToken = true, // default customer
  }) async {
    try {
      final qrUrl = Uri.parse(whatsappQrUrl);
      final headers = await _getHeaders(useCustomerToken: useCustomerToken);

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

  // ===========================================================================
  // REPORTS
  // ===========================================================================
  Future<Uint8List> getSalesReport(Map<String, String> queryParameters) async {
    try {
      final type = queryParameters['type'] ?? 'daily';
      final endpoint = type == 'daily' ? '/reports/daily' : '/reports/range';

      Uri url = Uri.parse('$baseUrl$endpoint');

      final clean = Map<String, String>.from(queryParameters);
      clean.remove('type');

      if (clean.isNotEmpty) {
        url = url.replace(queryParameters: clean);
      }

      // report biasanya staff/admin
      final headers = await _getHeaders(useCustomerToken: false);

      final response = await http.get(url, headers: headers).timeout(timeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes;
      } else if (response.statusCode == 401) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('auth_token');
        await prefs.remove('user_data');
        throw ApiException(message: 'Token expired', statusCode: 401);
      } else {
        // coba parse error json
        try {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final errorMessage =
              decoded['message'] ?? 'Failed to get sales report';
          throw ApiException(
            message: errorMessage.toString(),
            statusCode: response.statusCode,
          );
        } catch (_) {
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

  Future<dynamic> getCashierDailyReport(
    String date, {
    String format = 'json',
  }) async {
    try {
      final endpoint = '/reports/cashier-daily';
      final queryParameters = {'date': date, 'format': format};

      Uri url = Uri.parse('$baseUrl$endpoint');
      url = url.replace(queryParameters: queryParameters);

      final headers = await _getHeaders(useCustomerToken: false);
      final response = await http.get(url, headers: headers).timeout(timeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }
}
