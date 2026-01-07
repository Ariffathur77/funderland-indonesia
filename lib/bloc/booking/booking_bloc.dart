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
    on<PayBooking>(_onPayBooking);
  }

  /// ✅ FIX UTAMA:
  /// Submit -> create draft -> langsung pay -> emit BookingSuccess yang sudah ada redirectUrl
  Future<void> _onSubmitBooking(
    SubmitBooking event,
    Emitter<BookingState> emit,
  ) async {
    emit(BookingLoading());
    try {
      // 1) create booking (DRAFT)
      final booking = await bookingRepository.createBooking(event.bookingData);

      final orderId = booking.orderId.trim();
      if (orderId.isEmpty) {
        emit(const BookingFailure("Order ID kosong dari server"));
        return;
      }

      // 2) langsung create midtrans redirect_url
      final payRes = await bookingRepository.payBooking(orderId);
      final redirectUrl = payRes.redirectUrl.trim();

      if (redirectUrl.isEmpty) {
        emit(
          const BookingFailure("Redirect URL kosong dari server (Midtrans)"),
        );
        return;
      }

      // 3) gabungkan redirectUrl ke BookingResponse supaya UI tinggal buka browser
      final merged = BookingResponse(
        id: booking.id,
        orderId: booking.orderId,
        eventId: booking.eventId,
        status: booking.status, // backend pay akan ubah PENDING, tapi gapapa
        redirectUrl: redirectUrl,
        createdAt: booking.createdAt,
        eventManagement: booking.eventManagement,
        totalAmount: booking.totalAmount,
      );

      emit(BookingSuccess(merged));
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

  /// (Optional) kalau kamu tetap butuh tombol bayar manual di tempat lain
  Future<void> _onPayBooking(
    PayBooking event,
    Emitter<BookingState> emit,
  ) async {
    emit(BookingPayLoading());
    try {
      final res = await bookingRepository.payBooking(event.orderId);

      final url = res.redirectUrl.trim();
      if (url.isEmpty) {
        emit(const BookingFailure('Redirect URL kosong dari server'));
        return;
      }

      emit(BookingPaySuccess(url));
    } catch (e) {
      emit(BookingFailure(e.toString()));
    }
  }
}
