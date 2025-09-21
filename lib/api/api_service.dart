// lib/api/api_service.dart

import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../models/user.dart';

class ApiService {
  final String _baseUrl = "https://28f93a844992.ngrok-free.app";
  final _storage = const FlutterSecureStorage();

  Future<void> _saveToken(String token) async {
    await _storage.write(key: 'auth_token', value: token);
  }

  // Method untuk membaca token
  Future<String?> getToken() async {
    return await _storage.read(key: 'auth_token');
  }

  // Method untuk menghapus token (untuk logout)
  Future<void> deleteToken() async {
    await _storage.delete(key: 'auth_token');
  }

  Future<User> register(
    String name,
    String phone,
    String email,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode({
        'name': name,
        'phone': phone,
        'email': email,
        'password': password,
      }),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      final jsonResponse = jsonDecode(response.body);
      return User.fromJson(jsonResponse['user']);
    } else {
      final jsonError = jsonDecode(response.body);
      throw Exception(jsonError['message'] ?? 'Gagal melakukan registrasi.');
    }
  }

  Future<User> login(String phone, String password) async {
    // ---- Langkah 1: Login untuk dapat token ----
    final loginResponse = await http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      // Kirim 'phone' bukan 'email'
      body: jsonEncode({'phone': phone, 'password': password}),
    );

    if (loginResponse.statusCode == 200) {
      final jsonResponse = jsonDecode(loginResponse.body);
      final token = jsonResponse['token'];

      // Simpan token ke secure storage
      await _saveToken(token);

      // ---- Langkah 2: Langsung panggil get profile ----
      try {
        final userProfile = await getUserProfile();
        return userProfile;
      } catch (e) {
        throw Exception('Login berhasil, tapi gagal mengambil data profil.');
      }
    } else {
      final jsonError = jsonDecode(loginResponse.body);
      throw Exception(jsonError['message'] ?? 'Gagal login.');
    }
  }

  // Pastikan fungsi getUserProfile Anda sudah ada
  Future<User> getUserProfile() async {
    String? token = await getToken();
    final response = await http.get(
      Uri.parse('$_baseUrl/auth/me'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      return User.fromJson(jsonDecode(response.body));
    } else {
      await deleteToken();
      throw Exception('Sesi telah berakhir, silakan login kembali.');
    }
  }
}
