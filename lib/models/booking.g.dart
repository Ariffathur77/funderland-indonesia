// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'booking.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookingData _$BookingDataFromJson(Map<String, dynamic> json) => BookingData(
  eventId: (json['event_id'] as num).toInt(),
  bookingDate: DateTime.parse(json['booking_date'] as String),
  phoneNumber: json['phone_number'] as String,
  customerName: json['customer_name'] as String?,
  ticketQuantity: (json['ticket_quantity'] as num).toInt(),
  companionQuantity: (json['companion_quantity'] as num).toInt(),
  paymentMethod: json['payment_method'] as String,
);

Map<String, dynamic> _$BookingDataToJson(BookingData instance) =>
    <String, dynamic>{
      'event_id': instance.eventId,
      'booking_date': _dateToString(instance.bookingDate),
      'phone_number': instance.phoneNumber,
      'customer_name': instance.customerName,
      'ticket_quantity': instance.ticketQuantity,
      'companion_quantity': instance.companionQuantity,
      'payment_method': instance.paymentMethod,
    };
