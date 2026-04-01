import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

class PrintingDioFactory {
  static const String _adminTokenKey = 'auth_token';

  static Future<Dio> create({bool debug = false}) async {
    final sp = await SharedPreferences.getInstance();
    final token = sp.getString(_adminTokenKey)?.trim();

    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://funderlandindonesia.com', // ✅ penting!
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        // sendTimeout causes error on Web for GET requests without body
        sendTimeout: kIsWeb ? null : const Duration(seconds: 30),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': token.toLowerCase().startsWith('bearer ')
                ? token
                : 'Bearer $token',
        },
      ),
    );

    if (debug) {
      dio.interceptors.add(
        LogInterceptor(
          request: true,
          requestBody: true,
          responseBody: true,
          error: true,
        ),
      );
    }

    return dio;
  }
}
