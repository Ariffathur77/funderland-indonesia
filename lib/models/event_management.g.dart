// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_management.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

EventManagement _$EventManagementFromJson(
  Map<String, dynamic> json,
) => EventManagement(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  description: json['description'] as String?,
  ticketPrice: (json['ticket_price'] as num?)?.toInt(),
  weekendPrice: (json['weekend_price'] as num?)?.toInt(),
  companionTicketPrice: (json['companion_ticket_price'] as num?)?.toInt(),
  companionWeekendPrice: (json['companion_weekend_price'] as num?)?.toInt(),
  freeCompanion: json['free_companion'] as bool,
  startDate: DateTime.parse(json['start_date'] as String),
  endDate: DateTime.parse(json['end_date'] as String),
  bannerImage: json['banner_image'] as String?,
  createdAt: DateTime.parse(json['created_at'] as String),
  updatedAt: DateTime.parse(json['updated_at'] as String),
  category: EventCategory.fromJson(json['category'] as Map<String, dynamic>),
  location: EventLocation.fromJson(json['location'] as Map<String, dynamic>),
  devices: (json['devices'] as List<dynamic>)
      .map((e) => Device.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$EventManagementToJson(EventManagement instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'description': instance.description,
      'ticket_price': instance.ticketPrice,
      'weekend_price': instance.weekendPrice,
      'companion_ticket_price': instance.companionTicketPrice,
      'companion_weekend_price': instance.companionWeekendPrice,
      'free_companion': instance.freeCompanion,
      'start_date': instance.startDate.toIso8601String(),
      'end_date': instance.endDate.toIso8601String(),
      'banner_image': instance.bannerImage,
      'created_at': instance.createdAt.toIso8601String(),
      'updated_at': instance.updatedAt.toIso8601String(),
      'category': instance.category.toJson(),
      'location': instance.location.toJson(),
      'devices': instance.devices.map((e) => e.toJson()).toList(),
    };
