import 'package:json_annotation/json_annotation.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/models/login_response.dart';

part 'sales_event.g.dart';

@JsonSerializable()
class SalesEvent {
  final String id;
  final DateTime bookingDate;
  final String phoneNumber;
  final int ticketQuantity;
  final int companionQuantity;
  final String paymentMethod;
  final String paymentStatus;
  final double totalAmount;
  final String orderId;
  final EventManagement event;
  final User? cashier; // Kasir yang menangani transaksi

  SalesEvent({
    required this.id,
    required this.bookingDate,
    required this.phoneNumber,
    required this.ticketQuantity,
    required this.companionQuantity,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.totalAmount,
    required this.orderId,
    required this.event,
    this.cashier,
  });

  factory SalesEvent.fromJson(Map<String, dynamic> json) =>
      _$SalesEventFromJson(json);

  Map<String, dynamic> toJson() => _$SalesEventToJson(this);

  // Helper methods
  String get cashierName => cashier?.name ?? 'System';
  String get customerPhone => phoneNumber.isNotEmpty ? phoneNumber : 'N/A';
  String get eventName => event.name;
  int get totalTickets => ticketQuantity + companionQuantity;

  // Generate QR codes for each ticket
  List<String> get ticketQRCodes {
    List<String> codes = [];
    for (int i = 0; i < ticketQuantity; i++) {
      codes.add('${orderId}_TICKET_${i + 1}');
    }
    for (int i = 0; i < companionQuantity; i++) {
      codes.add('${orderId}_COMPANION_${i + 1}');
    }
    return codes;
  }
}
