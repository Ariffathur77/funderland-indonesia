import 'package:json_annotation/json_annotation.dart';

part 'print_queue_item.g.dart';

@JsonSerializable()
class PrintQueueItem {
  @JsonKey(name: 'order_id')
  final String orderId;

  @JsonKey(name: 'event_name')
  final String? eventName;

  @JsonKey(name: 'booking_date')
  final String? bookingDate;

  @JsonKey(name: 'customer_phone')
  final String? customerPhone;

  final List<TicketItem> tickets;

  const PrintQueueItem({
    required this.orderId,
    this.eventName,
    this.bookingDate,
    this.customerPhone,
    required this.tickets,
  });

  factory PrintQueueItem.fromJson(Map<String, dynamic> json) =>
      _$PrintQueueItemFromJson(json);

  Map<String, dynamic> toJson() => _$PrintQueueItemToJson(this);
}

@JsonSerializable()
class TicketItem {
  @JsonKey(name: 'ticket_type')
  final String ticketType;

  @JsonKey(name: 'qr_code')
  final String qrCode;

  const TicketItem({required this.ticketType, required this.qrCode});

  factory TicketItem.fromJson(Map<String, dynamic> json) =>
      _$TicketItemFromJson(json);

  Map<String, dynamic> toJson() => _$TicketItemToJson(this);
}
