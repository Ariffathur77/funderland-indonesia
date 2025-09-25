import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/device.dart';
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:json_annotation/json_annotation.dart';

part 'event_management.g.dart';

@JsonSerializable(
  explicitToJson: true,
) // `explicitToJson` penting untuk nested list/object
class EventManagement extends Equatable {
  final int id;
  final String name;
  final String? description;

  // Mapping snake_case dari JSON ke camelCase di Dart
  @JsonKey(name: 'ticket_price')
  final int ticketPrice;

  @JsonKey(name: 'weekend_price')
  final int weekendPrice;

  @JsonKey(name: 'companion_ticket_price')
  final int companionTicketPrice;

  @JsonKey(name: 'companion_weekend_price')
  final int companionWeekendPrice;

  @JsonKey(name: 'free_companion')
  final bool freeCompanion;

  @JsonKey(name: 'start_date')
  final DateTime startDate;

  @JsonKey(name: 'end_date')
  final DateTime endDate;

  @JsonKey(name: 'banner_image')
  final String? bannerImage;

  @JsonKey(name: 'created_at')
  final DateTime createdAt;

  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  // Nested Objects
  final EventCategory category;
  final EventLocation location;
  final List<Device> devices;

  const EventManagement({
    required this.id,
    required this.name,
    this.description,
    required this.ticketPrice,
    required this.weekendPrice,
    required this.companionTicketPrice,
    required this.companionWeekendPrice,
    required this.freeCompanion,
    required this.startDate,
    required this.endDate,
    this.bannerImage,
    required this.createdAt,
    required this.updatedAt,
    required this.category,
    required this.location,
    required this.devices,
  });

  // Boilerplate dari JsonSerializable
  factory EventManagement.fromJson(Map<String, dynamic> json) =>
      _$EventManagementFromJson(json);

  Map<String, dynamic> toJson() => _$EventManagementToJson(this);

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    ticketPrice,
    weekendPrice,
    companionTicketPrice,
    companionWeekendPrice,
    freeCompanion,
    startDate,
    endDate,
    bannerImage,
    createdAt,
    updatedAt,
    category,
    location,
    devices,
  ];
}
