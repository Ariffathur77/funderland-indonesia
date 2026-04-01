// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'login_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LoginResponse _$LoginResponseFromJson(Map<String, dynamic> json) =>
    LoginResponse(
      status: json['status'] as String,
      message: json['message'] as String,
      data: LoginData.fromJson(json['data'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$LoginResponseToJson(LoginResponse instance) =>
    <String, dynamic>{
      'status': instance.status,
      'message': instance.message,
      'data': instance.data,
    };

LoginData _$LoginDataFromJson(Map<String, dynamic> json) => LoginData(
  token: json['token'] as String,
  refreshToken: json['refresh_token'] as String,
  user: User.fromJson(json['user'] as Map<String, dynamic>),
);

User _$UserFromJson(Map<String, dynamic> json) => User(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  username: json['username'] as String,
  email: json['email'] as String,
  phone: json['phone'] as String,
  role: AuthRole.fromJson(json['role'] as Map<String, dynamic>),
  isActive: json['is_active'] as bool,
  shift: json['shift'] as String?,
  shiftStart: json['shift_start'] as String?,
  shiftEnd: json['shift_end'] as String?,
  currentShift: json['current_shift'] as String?,
  shiftName: json['shift_name'] as String?,
  accessibleLocations: (json['accessible_locations'] as List<dynamic>?)
      ?.map((e) => AccessibleLocation.fromJson(e as Map<String, dynamic>))
      .toList(),
  currentLocation: json['current_location'] == null
      ? null
      : AccessibleLocation.fromJson(
          json['current_location'] as Map<String, dynamic>,
        ),
);

AuthRole _$AuthRoleFromJson(Map<String, dynamic> json) => AuthRole(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  permissions: json['permissions'] == null
      ? []
      : parsePermissionsToStrings(json['permissions']),
);

Map<String, dynamic> _$AuthRoleToJson(AuthRole instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'permissions': instance.permissions,
};
