import 'package:json_annotation/json_annotation.dart';

part 'login_response.g.dart';

@JsonSerializable()
class LoginResponse {
  final String status;
  final String message;
  final LoginData data;

  LoginResponse({
    required this.status,
    required this.message,
    required this.data,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) =>
      _$LoginResponseFromJson(json);

  Map<String, dynamic> toJson() => _$LoginResponseToJson(this);

  // 🔥 Extension method untuk check permission
  bool hasPermission(String permissionCode) {
    return data.user.role.permissions.any((p) => p.code == permissionCode);
  }

  // Helper untuk get user
  User get user => data.user;

  // Helper untuk get token
  String get token => data.token;

  // Helper untuk get refresh token
  String get refreshToken => data.refreshToken;
}

@JsonSerializable()
class LoginData {
  final String token;
  @JsonKey(name: 'refresh_token')
  final String refreshToken;
  final User user;

  LoginData({
    required this.token,
    required this.refreshToken,
    required this.user,
  });

  factory LoginData.fromJson(Map<String, dynamic> json) =>
      _$LoginDataFromJson(json);

  Map<String, dynamic> toJson() => _$LoginDataToJson(this);
}

@JsonSerializable()
class User {
  final int id;
  final String name;
  final String username;
  final String email;
  final String phone;
  final Role role;
  @JsonKey(name: 'is_active')
  final bool isActive;
  final String? shift; // Shift kerja untuk kasir ('pagi', 'siang', 'malam')

  User({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
    required this.phone,
    required this.role,
    required this.isActive,
    this.shift,
  });

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);

  Map<String, dynamic> toJson() => _$UserToJson(this);

  @override
  String toString() {
    return 'User(id: $id, name: $name, username: $username, email: $email, '
        'phone: $phone, role: $role, isActive: $isActive, shift: $shift)';
  }

  // Helper method untuk check permission langsung dari user
  bool hasPermission(String permissionCode) {
    return role.permissions.any((p) => p.code == permissionCode);
  }

  // Helper untuk check apakah user punya salah satu dari beberapa permission
  bool hasAnyPermission(List<String> permissionCodes) {
    return permissionCodes.any((code) => hasPermission(code));
  }

  // Helper untuk check apakah user punya semua permission yang disebutkan
  bool hasAllPermissions(List<String> permissionCodes) {
    return permissionCodes.every((code) => hasPermission(code));
  }

  // Get permissions by group
  List<Permission> getPermissionsByGroup(String group) {
    return role.permissions.where((p) => p.group == group).toList();
  }
}

@JsonSerializable()
class Role {
  final int id;
  final String name;
  final List<Permission> permissions;

  Role({required this.id, required this.name, required this.permissions});

  factory Role.fromJson(Map<String, dynamic> json) => _$RoleFromJson(json);

  Map<String, dynamic> toJson() => _$RoleToJson(this);

  @override
  String toString() {
    return 'Role(id: $id, name: $name, permissions: $permissions)';
  }

  // Helper untuk get permission codes saja
  List<String> get permissionCodes => permissions.map((p) => p.code).toList();

  // Helper untuk group permissions
  Map<String, List<Permission>> get groupedPermissions {
    final Map<String, List<Permission>> grouped = {};
    for (var permission in permissions) {
      grouped.putIfAbsent(permission.group, () => []).add(permission);
    }
    return grouped;
  }
}

@JsonSerializable()
class Permission {
  final int id;
  final String code;
  final String name;
  final String group;

  Permission({
    required this.id,
    required this.code,
    required this.name,
    required this.group,
  });

  factory Permission.fromJson(Map<String, dynamic> json) =>
      _$PermissionFromJson(json);

  Map<String, dynamic> toJson() => _$PermissionToJson(this);

  @override
  String toString() {
    return 'Permission(id: $id, code: $code, name: $name, group: $group)';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Permission &&
          runtimeType == other.runtimeType &&
          code == other.code;

  @override
  int get hashCode => code.hashCode;
}
