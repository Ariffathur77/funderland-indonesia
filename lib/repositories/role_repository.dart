// repositories/role_repository.dart
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';

// Kelas helper untuk menampung hasil gabungan dari API agar lebih type-safe
class RolesAndPermissions {
  final List<Role> roles;
  final List<Permission> allPermissions;
  RolesAndPermissions({required this.roles, required this.allPermissions});
}

class RoleRepository {
  // Hanya bergantung pada ApiClient, tidak ada lagi http atau secure_storage di sini
  final ApiClient _apiClient;

  // Menerima ApiClient dari RepositoryProvider di main.dart
  RoleRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  /// Mengambil semua role dan semua permission yang tersedia dalam satu panggilan API.
  Future<RolesAndPermissions> getRolesAndPermissions() async {
    // Memanggil endpoint GET /roles/
    print('🔍 REQUESTING: GET /roles/');
    final data = await _apiClient.get('/roles/');
    print('📦 RAW RESPONSE: $data');

    // Parsing data yang diterima dari ApiClient
    // Response structure: {status, message, data: {roles, all_permissions}}
    try {
      final responseData = data['data'] as Map<String, dynamic>?;
      final rolesList = responseData?['roles'] as List?;
      final permissionsList = responseData?['all_permissions'] as List?;

      final roles = rolesList != null
          ? rolesList
                .map((json) => Role.fromJson(json as Map<String, dynamic>))
                .toList()
          : <Role>[];
      final allPermissions = permissionsList != null
          ? permissionsList
                .map(
                  (json) => Permission.fromJson(json as Map<String, dynamic>),
                )
                .toList()
          : <Permission>[];

      print(
        '✅ PARSED: ${roles.length} roles, ${allPermissions.length} permissions',
      );
      return RolesAndPermissions(roles: roles, allPermissions: allPermissions);
    } catch (e) {
      print('❌ PARSING ERROR: $e');
      print('Response structure: ${data.keys}');
      rethrow;
    }
  }

  /// Membuat role baru.
  Future<void> createRole({
    required String name,
    required List<int> permissionIds,
  }) async {
    print('➕ CREATE ROLE: $name with permissions: $permissionIds');

    // First, check if role name already exists locally
    final existingData = await getRolesAndPermissions();
    final roleExists = existingData.roles.any(
      (role) => role.name.toLowerCase() == name.toLowerCase(),
    );

    if (roleExists) {
      throw Exception('Role dengan nama "$name" sudah ada');
    }

    try {
      final response = await _apiClient.post(
        '/roles/',
        body: {'name': name, 'permission_ids': permissionIds},
      );
      print('✅ CREATE RESPONSE: $response');
    } catch (e) {
      print('❌ CREATE ERROR: $e');
      // Re-throw to let the bloc handle the error
      rethrow;
    }
  }

  /// Mengupdate role yang sudah ada.
  Future<void> updateRole({
    required int roleId,
    required String name,
    required List<int> permissionIds,
  }) async {
    print('🔄 UPDATE ROLE ID $roleId: $name with permissions: $permissionIds');

    // Check if the new name conflicts with existing roles (excluding current role)
    final existingData = await getRolesAndPermissions();
    final roleExists = existingData.roles.any(
      (role) =>
          role.id != roleId && role.name.toLowerCase() == name.toLowerCase(),
    );

    if (roleExists) {
      throw Exception('Role dengan nama "$name" sudah ada');
    }

    try {
      final response = await _apiClient.put(
        '/roles/$roleId',
        body: {'name': name, 'permission_ids': permissionIds},
      );
      print('✅ UPDATE RESPONSE: $response');
    } catch (e) {
      print('❌ UPDATE ERROR: $e');
      rethrow;
    }
  }

  /// Menghapus role berdasarkan ID.
  Future<void> deleteRole({required int roleId}) async {
    print('🗑️ DELETE ROLE ID: $roleId');
    final response = await _apiClient.delete('/roles/$roleId');
    print('✅ DELETE RESPONSE: $response');
  }
}
