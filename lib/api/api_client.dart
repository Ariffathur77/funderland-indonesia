import 'dart:async';
import 'dart:convert';
import 'dart:io';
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
  final String baseUrl =
      "https://f253b8b41656.ngrok-free.app"; // Update dengan URL backend Anda yang aktif
  final Duration timeout = const Duration(seconds: 30);
  // final _storage = const FlutterSecureStorage();

  Future<Map<String, String>> _getHeaders() async {
    // PERBAIKAN: Gunakan kunci 'auth_token' agar sama dengan di repository
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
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
        // KEMBALIKAN SELURUH BODY JSON, JANGAN DIBUKA BUNGKUSNYA
        return data;
      }
      final errorMessage =
          data['message'] ?? data['error'] ?? 'Terjadi kesalahan';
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
  }) async {
    try {
      Uri url = Uri.parse('$baseUrl$endpoint');
      if (queryParameters != null) {
        url = url.replace(queryParameters: queryParameters);
      }
      final response = await http
          .get(url, headers: await _getHeaders())
          .timeout(timeout);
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

  /// Mengirim request POST dengan multipart/form-data untuk upload file.
  Future<dynamic> multipartPost(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, String>? files,
  }) async {
    try {
      final url = Uri.parse('$baseUrl$endpoint');
      final request = http.MultipartRequest('POST', url);

      // Add headers (without Content-Type since it's multipart)
      final headers = await _getHeaders();
      headers.remove('Content-Type'); // Let http package set it
      request.headers.addAll(headers);

      // Add fields
      request.fields.addAll(fields);

      // Add files
      if (files != null) {
        for (var entry in files.entries) {
          request.files.add(
            await http.MultipartFile.fromPath(
              entry.key,
              entry.value,
              filename: entry.value.split('/').last,
            ),
          );
        }
      }

      final streamedResponse = await request.send().timeout(timeout);
      final response = await http.Response.fromStream(streamedResponse);

      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }

  /// Mengirim request PUT dengan multipart/form-data untuk upload file.
  Future<dynamic> multipartPut(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, String>? files,
  }) async {
    try {
      final url = Uri.parse('$baseUrl$endpoint');
      final request = http.MultipartRequest('PUT', url);

      // Add headers (without Content-Type since it's multipart)
      final headers = await _getHeaders();
      headers.remove('Content-Type'); // Let http package set it
      request.headers.addAll(headers);

      // Add fields
      request.fields.addAll(fields);

      // Add files
      if (files != null) {
        for (var entry in files.entries) {
          request.files.add(
            await http.MultipartFile.fromPath(
              entry.key,
              entry.value,
              filename: entry.value.split('/').last,
            ),
          );
        }
      }

      final streamedResponse = await request.send().timeout(timeout);
      final response = await http.Response.fromStream(streamedResponse);

      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Tidak dapat terhubung ke server');
    } on TimeoutException {
      throw ApiException(message: 'Koneksi timeout', statusCode: 408);
    }
  }
}
