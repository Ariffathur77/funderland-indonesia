import 'package:json_annotation/json_annotation.dart';

part 'role_models.g.dart';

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
}
