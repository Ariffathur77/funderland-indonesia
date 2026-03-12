import 'package:json_annotation/json_annotation.dart';

part 'login_response.g.dart';

// ===========================
// ✅ PERMISSION HELPER
// ===========================
List<String> parsePermissionsToStrings(dynamic raw) {
  if (raw is List) {
    return raw
        .map((e) {
          if (e is String) return e.trim();
          if (e is Map) {
            final v = e['code'] ?? e['name'] ?? e['permission'];
            return v?.toString().trim() ?? '';
          }
          return e.toString().trim();
        })
        .where((x) => x.isNotEmpty)
        .toList();
  }
  return <String>[];
}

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

  // ✅ check permission (string)
  bool hasPermission(String permissionCode) {
    return data.user.role.permissions.contains(permissionCode);
  }

  User get user => data.user;
  String get token => data.token;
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

  Map<String, dynamic> toJson() => {
    'token': token,
    'refresh_token': refreshToken,
    'user': user.toJson(),
  };
}

// ===========================
// ✅ ACCESSIBLE LOCATION
// ===========================
@JsonSerializable()
class AccessibleLocation {
  final int id;
  final String name;
  final String? address;

  AccessibleLocation({required this.id, required this.name, this.address});

  factory AccessibleLocation.fromJson(Map<String, dynamic> json) {
    return AccessibleLocation(
      id: json['id'] is int ? json['id'] as int : int.parse('${json['id']}'),
      name: (json['name'] ?? '').toString(),
      address: json['address']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'address': address};
}

@JsonSerializable()
class User {
  final int id;
  final String name;
  final String username;
  final String email;
  final String phone;
  final AuthRole role;

  @JsonKey(name: 'is_active')
  final bool isActive;

  final String? shift;

  @JsonKey(name: 'shift_start')
  final String? shiftStart;

  @JsonKey(name: 'shift_end')
  final String? shiftEnd;

  @JsonKey(name: 'current_shift')
  final String? currentShift;

  @JsonKey(name: 'shift_name')
  final String? shiftName;

  @JsonKey(name: 'accessible_locations')
  final List<AccessibleLocation>? accessibleLocations;

  @JsonKey(name: 'current_location')
  final AccessibleLocation? currentLocation;

  User({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
    required this.phone,
    required this.role,
    required this.isActive,
    this.shift,
    this.shiftStart,
    this.shiftEnd,
    this.currentShift,
    this.shiftName,
    this.accessibleLocations,
    this.currentLocation,
  });

  List<int> get locationIds =>
      (accessibleLocations ?? const []).map((loc) => loc.id).toList();

  List<String> get locationNames =>
      (accessibleLocations ?? const []).map((loc) => loc.name).toList();

  String get locationNamesString =>
      locationNames.isEmpty ? '' : locationNames.join(', ');

  int? get currentLocationId => currentLocation?.id;

  int? get locationId => locationIds.isNotEmpty ? locationIds.first : null;
  String? get locationName =>
      locationNames.isNotEmpty ? locationNames.first : null;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'username': username,
    'email': email,
    'phone': phone,
    'role': role.toJson(),
    'is_active': isActive,
    'shift': shift,
    'shift_start': shiftStart,
    'shift_end': shiftEnd,
    'current_shift': currentShift,
    'shift_name': shiftName,
    'accessible_locations': accessibleLocations
        ?.map((e) => e.toJson())
        .toList(),
    'current_location': currentLocation?.toJson(),
  };

  bool hasPermission(String permissionCode) {
    return role.permissions.contains(permissionCode);
  }

  bool hasAnyPermission(List<String> permissionCodes) {
    return permissionCodes.any((code) => hasPermission(code));
  }

  bool hasAllPermissions(List<String> permissionCodes) {
    return permissionCodes.every((code) => hasPermission(code));
  }
}

// ✅ AuthRole - untuk login/session (permissions = List<String>)
@JsonSerializable()
class AuthRole {
  final int id;
  final String name;

  // ✅ backend kirim List<String> -> kita parse aman
  @JsonKey(fromJson: parsePermissionsToStrings, defaultValue: <String>[])
  final List<String> permissions;

  AuthRole({required this.id, required this.name, required this.permissions});

  factory AuthRole.fromJson(Map<String, dynamic> json) =>
      _$AuthRoleFromJson(json);
  Map<String, dynamic> toJson() => _$AuthRoleToJson(this);

  @override
  String toString() {
    return 'AuthRole(id: $id, name: $name, permissions: $permissions)';
  }

  List<String> get permissionCodes => permissions;
}
