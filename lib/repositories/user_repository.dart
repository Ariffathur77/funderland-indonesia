import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';

class UserRepository {
  final ApiClient _apiClient;

  UserRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  /// Mengambil semua user
  Future<List<User>> getUsers() async {
    try {
      final data = await _apiClient.get('/users/');

      // Check if response is null
      if (data == null) {
        return <User>[];
      }

      // Check if response is a Map
      if (data is! Map<String, dynamic>) {
        return <User>[];
      }

      // Parsing data yang diterima dari ApiClient
      // Response structure: {status, message, data: [user1, user2, ...]}
      final usersList = data['data'] as List?;
      if (usersList == null) {
        return <User>[];
      }

      final users = usersList
          .map((json) {
            try {
              return User.fromJson(json as Map<String, dynamic>);
            } catch (e) {
              return null;
            }
          })
          .where((user) => user != null)
          .cast<User>()
          .toList();

      return users;
    } catch (e) {
      return <User>[];
    }
  }

  /// Mengambil user dengan role kasir saja
  Future<List<User>> getCashiers() async {
    try {
      // Try to get cashiers directly from API first
      try {
        final data = await _apiClient.get('/users/cashiers');

        if (data != null && data is Map<String, dynamic>) {
          final cashiersList = data['data'] as List?;
          if (cashiersList != null) {
            final cashiers = cashiersList
                .map((json) {
                  try {
                    return User.fromJson(json as Map<String, dynamic>);
                  } catch (e) {
                    return null;
                  }
                })
                .where((user) => user != null)
                .cast<User>()
                .toList();

            return cashiers;
          }
        }
        // ignore: empty_catches
      } catch (apiError) {}

      // Fallback: get all users and filter
      final allUsers = await getUsers();

      // Filter hanya user dengan role kasir (role.id untuk kasir)
      final cashiers = allUsers.where((user) {
        // Filter berdasarkan role name atau id
        // Asumsikan role dengan nama mengandung 'kasir' atau role.id = 3
        return user.role.name.toLowerCase().contains('kasir') ||
            user.role.id == 3;
      }).toList();

      return cashiers;
    } catch (e) {
      return <User>[];
    }
  }

  /// Mengambil user berdasarkan ID
  Future<User> getUserById(int userId) async {
    final data = await _apiClient.get('/users/$userId');

    try {
      final responseData = data['data'] as Map<String, dynamic>?;
      return User.fromJson(responseData as Map<String, dynamic>);
    } catch (e) {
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
    String? shift, // Shift kerja untuk kasir ('pagi', 'siang', 'malam')
  }) async {
    try {
      final body = <String, dynamic>{
        'name': name,
        'username': username,
        'email': email,
        'phone': phone,
        'password': password,
        'role_id': roleId,
      };

      // Tambahkan shift jika disediakan (khusus untuk kasir)
      if (shift != null && shift.isNotEmpty) {
        body['shift'] = shift;
      }

      await _apiClient.post('/users/', body: body);
    } catch (e) {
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
    String? shift, // Shift kerja untuk kasir ('pagi', 'siang', 'malam')
  }) async {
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

      // Tambahkan shift jika disediakan (khusus untuk kasir)
      if (shift != null) {
        body['shift'] = shift;
      }

      await _apiClient.put('/users/$userId', body: body);
    } catch (e) {
      rethrow;
    }
  }

  /// Menghapus user berdasarkan ID
  Future<void> deleteUser({required int userId}) async {
    try {
      await _apiClient.delete('/users/$userId');
    } catch (e) {
      rethrow;
    }
  }
}
