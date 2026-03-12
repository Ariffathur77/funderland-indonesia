import 'package:equatable/equatable.dart';

/// Model untuk sale_events dari API
/// Digunakan untuk transaksi CASH dengan sale_event_id yang valid
class SaleEvent extends Equatable {
  final int id;
  final String ticketType; // "REGULAR" / "COMPANION"
  final String dayType; // "weekday" / "weekend"
  final int price;
  final int weekendPrice; // ✅ Weekend price field
  final int eventManagementId;

  const SaleEvent({
    required this.id,
    required this.ticketType,
    required this.dayType,
    required this.price,
    required this.weekendPrice,
    required this.eventManagementId,
  });

  factory SaleEvent.fromJson(Map<String, dynamic> json) {
    return SaleEvent(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      // ✅ Support multiple key names
      ticketType:
          json['ticket_type']?.toString() ??
          json['ticketType']?.toString() ??
          json['ticket_type']?.toString() ??
          '',
      dayType:
          json['day_type']?.toString() ??
          json['dayType']?.toString() ??
          json['day_type']?.toString() ??
          '',
      price: json['price'] is int
          ? json['price'] as int
          : int.tryParse('${json['price']}') ?? 0,
      // ✅ Parse weekend price from multiple possible field names
      weekendPrice: (json['weekend_price'] is int)
          ? json['weekend_price'] as int
          : (json['weekendPrice'] is int)
          ? json['weekendPrice'] as int
          : int.tryParse('${json['weekend_price']}') ?? 0,
      eventManagementId: json['event_management_id'] is int
          ? json['event_management_id'] as int
          : int.tryParse('${json['event_management_id']}') ??
                (json['eventManagementId'] is int
                    ? json['eventManagementId'] as int
                    : int.tryParse('${json['eventManagementId']}') ?? 0),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'ticket_type': ticketType,
      'day_type': dayType,
      'price': price,
      'weekend_price': weekendPrice,
      'event_management_id': eventManagementId,
    };
  }

  @override
  List<Object?> get props => [
    id,
    ticketType,
    dayType,
    price,
    weekendPrice,
    eventManagementId,
  ];
}
