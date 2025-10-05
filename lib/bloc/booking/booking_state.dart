part of 'booking_bloc.dart';

abstract class BookingState extends Equatable {
  const BookingState();
  @override
  List<Object> get props => [];
}

class BookingInitial extends BookingState {}

class BookingLoading extends BookingState {}

class BookingSuccess extends BookingState {
  final BookingResponse bookingResponse;
  const BookingSuccess(this.bookingResponse);

  @override
  List<Object> get props => [bookingResponse];
}

class BookingFailure extends BookingState {
  final String error;
  const BookingFailure(this.error);

  @override
  List<Object> get props => [error];
}
