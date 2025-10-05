import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';

part 'booking_event.dart';
part 'booking_state.dart';

class BookingBloc extends Bloc<BookingEvent, BookingState> {
  final BookingRepository bookingRepository;

  BookingBloc({required this.bookingRepository}) : super(BookingInitial()) {
    on<SubmitBooking>(_onSubmitBooking);
    on<CheckBookingStatus>(_onCheckBookingStatus);
  }

  Future<void> _onSubmitBooking(
    SubmitBooking event,
    Emitter<BookingState> emit,
  ) async {
    emit(BookingLoading());
    try {
      final response = await bookingRepository.createBooking(event.bookingData);
      emit(BookingSuccess(response));
    } catch (e) {
      emit(BookingFailure(e.toString()));
    }
  }

  Future<void> _onCheckBookingStatus(
    CheckBookingStatus event,
    Emitter<BookingState> emit,
  ) async {
    emit(BookingLoading());
    try {
      final booking = await bookingRepository.getBooking(event.orderId);
      emit(BookingSuccess(booking));
    } catch (e) {
      emit(BookingFailure(e.toString()));
    }
  }
}
