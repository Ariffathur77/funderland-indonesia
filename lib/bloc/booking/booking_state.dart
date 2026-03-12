part of 'booking_bloc.dart';

abstract class BookingState extends Equatable {
  const BookingState();

  @override
  List<Object?> get props => [];
}

class BookingInitial extends BookingState {}

class BookingLoading extends BookingState {}

class BookingPayLoading extends BookingState {}

class BookingSuccess extends BookingState {
  final BookingResponse booking;

  const BookingSuccess(this.booking);

  @override
  List<Object?> get props => [booking];
}

class BookingCashSuccess extends BookingState {
  final BookingResponse booking;

  const BookingCashSuccess(this.booking);

  @override
  List<Object?> get props => [booking];
}

class BookingPaySuccess extends BookingState {
  final String redirectUrl;

  const BookingPaySuccess(this.redirectUrl);

  @override
  List<Object?> get props => [redirectUrl];
}

class BookingFailure extends BookingState {
  final String message;

  const BookingFailure(this.message);

  @override
  List<Object?> get props => [message];
}
