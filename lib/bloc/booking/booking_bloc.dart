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
    on<SubmitCashTransaction>(_onSubmitCashTransaction);
    on<CheckBookingStatus>(_onCheckBookingStatus);
    on<PayBooking>(_onPayBooking);
  }

  /// ✅ Handler untuk CASH transaction (details array)
  Future<void> _onSubmitCashTransaction(
    SubmitCashTransaction event,
    Emitter<BookingState> emit,
  ) async {
    emit(BookingLoading());
    try {
      final booking = await bookingRepository.payCash(
        details: event.details,
        cashReceived: event.cashReceived,
        customerPhone: event.customerPhone,
        sendWhatsapp: event.sendWhatsapp,
      );

      final orderId = booking.orderId.trim();
      if (orderId.isEmpty) {
        emit(const BookingFailure("Order ID kosong dari server"));
        return;
      }

      emit(BookingCashSuccess(booking));
    } catch (e) {
      final msg = e
          .toString()
          .replaceFirst(RegExp(r'^Exception:\s*'), '')
          .trim();
      emit(BookingFailure(msg));
    }
  }

  /// ✅ FIX UTAMA:
  /// - TUNAI/NON-TUNAI: /bookings -> selesai (PAID)
  /// - MIDTRANS: /bookings -> /pay -> redirect_url (MERGE TANPA HILANG FIELD)
  Future<void> _onSubmitBooking(
    SubmitBooking event,
    Emitter<BookingState> emit,
  ) async {
    emit(BookingLoading());

    try {
      // ✅ pakai normalisasi yg sama kayak model
      final pmNorm = (event.bookingData.toJson()['payment_method'] ?? '')
          .toString()
          .trim()
          .toUpperCase();

      // ✅ 1) CREATE BOOKING dulu (baik POS maupun MIDTRANS)
      final booking = await bookingRepository.createBooking(event.bookingData);

      final orderId = booking.orderId.trim();
      if (orderId.isEmpty) {
        emit(const BookingFailure("Order ID kosong dari server"));
        return;
      }

      // ✅ 2) POS: langsung sukses
      if (pmNorm == 'TUNAI' || pmNorm == 'NON-TUNAI') {
        emit(BookingSuccess(booking));
        return;
      }

      // ✅ 3) MIDTRANS: ambil redirect_url
      final payRes = await bookingRepository.payBooking(orderId);
      final redirectUrl = payRes.redirectUrl.trim();

      if (redirectUrl.isEmpty) {
        emit(
          const BookingFailure("Redirect URL kosong dari server (Midtrans)"),
        );
        return;
      }

      // ✅ 4) MERGE TANPA HILANG FIELD:
      // Pakai toJson() booking yang sudah lengkap (termasuk price_lock, add_ons, dll)
      // lalu inject redirect_url, parse balik via fromJson()
      final mergedMap = booking.toJson();
      mergedMap['redirect_url'] = redirectUrl;

      final merged = BookingResponse.fromJson(mergedMap);

      emit(BookingSuccess(merged));
    } catch (e) {
      final msg = e
          .toString()
          .replaceFirst(RegExp(r'^Exception:\s*'), '')
          .trim();
      emit(BookingFailure(msg));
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
      final msg = e
          .toString()
          .replaceFirst(RegExp(r'^Exception:\s*'), '')
          .trim();
      emit(BookingFailure(msg));
    }
  }

  /// Optional: tombol bayar manual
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
      final msg = e
          .toString()
          .replaceFirst(RegExp(r'^Exception:\s*'), '')
          .trim();
      emit(BookingFailure(msg));
    }
  }
}
