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
