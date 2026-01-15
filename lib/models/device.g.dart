// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Device _$DeviceFromJson(Map<String, dynamic> json) => Device(
  id: _intOrZero(json['id']),
  name: _stringOrEmpty(json['name']),
  description: _stringOrEmpty(json['description']),
  apiKey: _stringOrEmpty(json['api_key']),
  type: _stringOrEmpty(json['type']),
  locationId: _intOrZero(json['location_id']),
  isActive: json['is_active'] as bool,
  connectionDetails: json['connection_details'] as Map<String, dynamic>?,
  createdAt: _dateTimeOrNull(json['created_at']),
  updatedAt: _dateTimeOrNull(json['updated_at']),
);

Map<String, dynamic> _$DeviceToJson(Device instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'description': instance.description,
  'api_key': instance.apiKey,
  'type': instance.type,
  'location_id': instance.locationId,
  'is_active': instance.isActive,
  'connection_details': instance.connectionDetails,
  'created_at': instance.createdAt?.toIso8601String(),
  'updated_at': instance.updatedAt?.toIso8601String(),
};
