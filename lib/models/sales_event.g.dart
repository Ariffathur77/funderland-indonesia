// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sales_event.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SalesEvent _$SalesEventFromJson(Map<String, dynamic> json) => SalesEvent(
  id: json['id'] as String,
  bookingDate: DateTime.parse(json['bookingDate'] as String),
  phoneNumber: json['phoneNumber'] as String,
  ticketQuantity: (json['ticketQuantity'] as num).toInt(),
  companionQuantity: (json['companionQuantity'] as num).toInt(),
  paymentMethod: json['paymentMethod'] as String,
  paymentStatus: json['paymentStatus'] as String,
  totalAmount: (json['totalAmount'] as num).toDouble(),
  orderId: json['orderId'] as String,
  event: EventManagement.fromJson(json['event'] as Map<String, dynamic>),
  cashier: json['cashier'] == null
      ? null
      : User.fromJson(json['cashier'] as Map<String, dynamic>),
);

Map<String, dynamic> _$SalesEventToJson(SalesEvent instance) =>
    <String, dynamic>{
      'id': instance.id,
      'bookingDate': instance.bookingDate.toIso8601String(),
      'phoneNumber': instance.phoneNumber,
      'ticketQuantity': instance.ticketQuantity,
      'companionQuantity': instance.companionQuantity,
      'paymentMethod': instance.paymentMethod,
      'paymentStatus': instance.paymentStatus,
      'totalAmount': instance.totalAmount,
      'orderId': instance.orderId,
      'event': instance.event,
      'cashier': instance.cashier,
    };
