part of 'booking_bloc.dart';

abstract class BookingEvent extends Equatable {
  const BookingEvent();

  @override
  List<Object?> get props => [];
}

class SubmitBooking extends BookingEvent {
  final BookingData bookingData;

  const SubmitBooking(this.bookingData);

  @override
  List<Object?> get props => [bookingData];
}

class SubmitCashTransaction extends BookingEvent {
  final List<Map<String, dynamic>> details;
  final int cashReceived;
  final String customerPhone;
  final bool sendWhatsapp;

  const SubmitCashTransaction({
    required this.details,
    required this.cashReceived,
    required this.customerPhone,
    required this.sendWhatsapp,
  });

  @override
  List<Object?> get props => [
    details,
    cashReceived,
    customerPhone,
    sendWhatsapp,
  ];
}

class CheckBookingStatus extends BookingEvent {
  final String orderId;

  const CheckBookingStatus(this.orderId);

  @override
  List<Object?> get props => [orderId];
}

class PayBooking extends BookingEvent {
  final String orderId;

  const PayBooking(this.orderId);

  @override
  List<Object?> get props => [orderId];
}
