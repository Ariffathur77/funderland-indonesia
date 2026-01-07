// Di file baru: lib/models/booking.dart

import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart'; // <-- Import intl
import 'package:json_annotation/json_annotation.dart';

part 'booking.g.dart';

String _dateToString(DateTime date) {
  return DateFormat('yyyy-MM-dd').format(date);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class BookingData extends Equatable {
  final int eventId;

  @JsonKey(toJson: _dateToString)
  final DateTime bookingDate;

  final String phoneNumber;
  final String? customerName;
  final int ticketQuantity;
  final int companionQuantity;
  final String paymentMethod;

  const BookingData({
    required this.eventId,
    required this.bookingDate,
    required this.phoneNumber,
    this.customerName, // Will be populated from auth in backend if null
    required this.ticketQuantity,
    required this.companionQuantity,
    required this.paymentMethod,
  });

  factory BookingData.fromJson(Map<String, dynamic> json) =>
      _$BookingDataFromJson(json);
  Map<String, dynamic> toJson() => _$BookingDataToJson(this);

  @override
  List<Object?> get props => [
    eventId,
    bookingDate,
    phoneNumber,
    customerName,
    ticketQuantity,
    companionQuantity,
    paymentMethod,
  ];
}

// Model untuk respons dari server
// Updated to match actual backend response structure
class BookingResponse extends Equatable {
  final int id;
  final String orderId;
  @JsonKey(name: 'event_management_id')
  final int eventId;
  final String status;
  final String? redirectUrl;
  final DateTime? createdAt;

  // Additional fields that might be in the response
  final Map<String, dynamic>? eventManagement;
  final int? totalAmount; // Make optional since it's not in current response

  const BookingResponse({
    required this.id,
    required this.orderId,
    required this.eventId,
    required this.status,
    this.redirectUrl,
    this.createdAt,
    this.eventManagement,
    this.totalAmount,
  });

  // Custom fromJson to handle the actual backend response
  factory BookingResponse.fromJson(Map<String, dynamic> json) {
    // Handle both direct data object and wrapped response
    final data = json['data'] ?? json;

    return BookingResponse(
      id: data['id'] ?? 0,
      orderId: data['order_id'] ?? '',
      eventId: data['event_management_id'] ?? data['event_id'] ?? 0,
      status: json['status'] ?? data['status'] ?? 'unknown',
      redirectUrl:
          data['redirect_url'] ?? data['redirectUrl'] ?? data['payment_url'],
      createdAt: data['created_at'] != null
          ? DateTime.tryParse(data['created_at'])
          : null,
      eventManagement: data['event_management'],
      totalAmount: data['total_amount'] ?? data['totalAmount'],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'order_id': orderId,
    'event_management_id': eventId,
    'status': status,
    if (redirectUrl != null) 'redirect_url': redirectUrl,
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    if (eventManagement != null) 'event_management': eventManagement,
    if (totalAmount != null) 'total_amount': totalAmount,
  };

  @override
  List<Object?> get props => [
    id,
    orderId,
    eventId,
    status,
    redirectUrl,
    createdAt,
    eventManagement,
    totalAmount,
  ];
}

class PayBookingResponse {
  final String redirectUrl;

  PayBookingResponse({required this.redirectUrl});

  factory PayBookingResponse.fromJson(Map<String, dynamic> json) {
    return PayBookingResponse(
      redirectUrl: (json['redirect_url'] ?? json['redirectUrl'] ?? '')
          .toString(),
    );
  }
}
