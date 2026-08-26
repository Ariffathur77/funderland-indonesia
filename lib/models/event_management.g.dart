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
  cashEnabled: json['cash_enabled'] as bool? ?? true,
  midtransEnabled: json['midtrans_enabled'] as bool? ?? true,
  nonTunaiEnabled: json['non_tunai_enabled'] as bool? ?? true,
  promoB2g1Enabled: json['promo_b2g1_enabled'] as bool? ?? false,
  promoB2g1MinQty: (json['promo_b2g1_min_qty'] as num?)?.toInt() ?? 2,
  promoB2g1GetQty: (json['promo_b2g1_get_qty'] as num?)?.toInt() ?? 1,
  percent: (json['percent'] as num?)?.toDouble(),
  promoEnabled: json['promo_enabled'] as bool,
  promoPrice: (json['promo_price'] as num?)?.toInt(),
  promoWeekendPrice: (json['promo_weekend_price'] as num?)?.toInt(),
  promoStartDate: json['promo_start_date'] == null
      ? null
      : DateTime.parse(json['promo_start_date'] as String),
  promoEndDate: json['promo_end_date'] == null
      ? null
      : DateTime.parse(json['promo_end_date'] as String),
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
  saleEvents:
      (json['sale_events'] as List<dynamic>?)
          ?.map((e) => SaleEvent.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  priceSchedules:
      (json['price_schedules'] as List<dynamic>?)
          ?.map((e) => EventPriceSchedule.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$EventManagementToJson(
  EventManagement instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'description': instance.description,
  'ticket_price': instance.ticketPrice,
  'weekend_price': instance.weekendPrice,
  'companion_ticket_price': instance.companionTicketPrice,
  'companion_weekend_price': instance.companionWeekendPrice,
  'free_companion': instance.freeCompanion,
  'cash_enabled': instance.cashEnabled,
  'midtrans_enabled': instance.midtransEnabled,
  'non_tunai_enabled': instance.nonTunaiEnabled,
  'promo_b2g1_enabled': instance.promoB2g1Enabled,
  'promo_b2g1_min_qty': instance.promoB2g1MinQty,
  'promo_b2g1_get_qty': instance.promoB2g1GetQty,
  'percent': instance.percent,
  'promo_enabled': instance.promoEnabled,
  'promo_price': instance.promoPrice,
  'promo_weekend_price': instance.promoWeekendPrice,
  'promo_start_date': instance.promoStartDate?.toIso8601String(),
  'promo_end_date': instance.promoEndDate?.toIso8601String(),
  'start_date': instance.startDate.toIso8601String(),
  'end_date': instance.endDate.toIso8601String(),
  'banner_image': instance.bannerImage,
  'created_at': instance.createdAt.toIso8601String(),
  'updated_at': instance.updatedAt.toIso8601String(),
  'category': instance.category.toJson(),
  'location': instance.location.toJson(),
  'devices': instance.devices.map((e) => e.toJson()).toList(),
  'sale_events': instance.saleEvents.map((e) => e.toJson()).toList(),
  'price_schedules': instance.priceSchedules.map((e) => e.toJson()).toList(),
};
