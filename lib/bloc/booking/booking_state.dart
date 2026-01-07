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
  final BookingResponse bookingResponse;
  const BookingSuccess(this.bookingResponse);

  @override
  List<Object?> get props => [bookingResponse];
}

class BookingPaySuccess extends BookingState {
  final String redirectUrl;
  const BookingPaySuccess(this.redirectUrl);

  @override
  List<Object?> get props => [redirectUrl];
}

class BookingFailure extends BookingState {
  final String error;
  const BookingFailure(this.error);

  @override
  List<Object?> get props => [error];
}
