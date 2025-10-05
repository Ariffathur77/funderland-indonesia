import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';

class UserRepository {
  final ApiClient _apiClient;

  UserRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  /// Mengambil semua user
  Future<List<User>> getUsers() async {
    print('🔍 REQUESTING: GET /users/');
    final data = await _apiClient.get('/users/');
    print('📦 RAW RESPONSE: $data');

    // Parsing data yang diterima dari ApiClient
    // Response structure: {status, message, data: [user1, user2, ...]}
    try {
      final usersList = data['data'] as List?;
      final users = usersList != null
          ? usersList
                .map((json) => User.fromJson(json as Map<String, dynamic>))
                .toList()
          : <User>[];

      print('✅ PARSED: ${users.length} users');
      return users;
    } catch (e) {
      print('❌ PARSING ERROR: $e');
      print('Response structure: ${data.keys}');
      rethrow;
    }
  }

  /// Mengambil user berdasarkan ID
  Future<User> getUserById(int userId) async {
    print('🔍 REQUESTING: GET /users/$userId');
    final data = await _apiClient.get('/users/$userId');
    print('📦 RAW RESPONSE: $data');

    try {
      final responseData = data['data'] as Map<String, dynamic>?;
      return User.fromJson(responseData as Map<String, dynamic>);
    } catch (e) {
      print('❌ PARSING ERROR: $e');
      rethrow;
    }
  }

  /// Membuat user baru
  Future<void> createUser({
    required String name,
    required String username,
    required String email,
    required String phone,
    required String password,
    required int roleId,
  }) async {
    print('➕ CREATE USER: $name ($username)');
    try {
      final response = await _apiClient.post(
        '/users/',
        body: {
          'name': name,
          'username': username,
          'email': email,
          'phone': phone,
          'password': password,
          'role_id': roleId,
        },
      );
      print('✅ CREATE RESPONSE: $response');
    } catch (e) {
      print('❌ CREATE ERROR: $e');
      rethrow;
    }
  }

  /// Mengupdate user yang sudah ada
  Future<void> updateUser({
    required int userId,
    required String name,
    required String username,
    required String email,
    required String phone,
    int? roleId,
  }) async {
    print('🔄 UPDATE USER ID $userId: $name ($username)');
    try {
      final body = <String, dynamic>{
        'name': name,
        'username': username,
        'email': email,
        'phone': phone,
      };
      if (roleId != null) {
        body['role_id'] = roleId;
      }

      final response = await _apiClient.put('/users/$userId', body: body);
      print('✅ UPDATE RESPONSE: $response');
    } catch (e) {
      print('❌ UPDATE ERROR: $e');
      rethrow;
    }
  }

  /// Menghapus user berdasarkan ID
  Future<void> deleteUser({required int userId}) async {
    print('🗑️ DELETE USER ID: $userId');
    try {
      final response = await _apiClient.delete('/users/$userId');
      print('✅ DELETE RESPONSE: $response');
    } catch (e) {
      print('❌ DELETE ERROR: $e');
      rethrow;
    }
  }
}
