// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'print_queue_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PrintQueueItem _$PrintQueueItemFromJson(Map<String, dynamic> json) =>
    PrintQueueItem(
      orderId: json['order_id'] as String,
      eventName: json['event_name'] as String?,
      bookingDate: json['booking_date'] as String?,
      customerPhone: json['customer_phone'] as String?,
      tickets:
          (json['tickets'] as List<dynamic>?)
              ?.map((e) => TicketItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

Map<String, dynamic> _$PrintQueueItemToJson(PrintQueueItem instance) =>
    <String, dynamic>{
      'order_id': instance.orderId,
      'event_name': instance.eventName,
      'booking_date': instance.bookingDate,
      'customer_phone': instance.customerPhone,
      'tickets': instance.tickets.map((e) => e.toJson()).toList(),
    };

TicketItem _$TicketItemFromJson(Map<String, dynamic> json) => TicketItem(
  ticketType: json['ticket_type'] as String,
  qrCode: json['qr_code'] as String,
);

Map<String, dynamic> _$TicketItemToJson(TicketItem instance) =>
    <String, dynamic>{
      'ticket_type': instance.ticketType,
      'qr_code': instance.qrCode,
    };
