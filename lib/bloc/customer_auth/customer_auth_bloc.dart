import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/repositories/customer_auth_repository.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'customer_auth_event.dart';
import 'customer_auth_state.dart';
import 'package:funderland_indonesia/utils/session_time.dart';

class CustomerAuthBloc extends Bloc<CustomerAuthEvent, CustomerAuthState> {
  final CustomerAuthRepository customerAuthRepository;
  bool _justLoggedOut = false;

  CustomerAuthBloc({required this.customerAuthRepository})
    : super(CustomerAuthInitial()) {
    on<CustomerAuthAppStarted>(_onCustomerAuthAppStarted);
    on<CustomerAuthLoginRequested>(_onCustomerLoginRequested);
    on<CustomerAuthRegisterRequested>(_onCustomerRegisterRequested);
    on<CustomerLogoutRequested>(_onCustomerLogoutRequested);
    on<CustomerAuthChangePasswordRequested>(_onCustomerChangePasswordRequested);
    on<CustomerAuthResetPasswordRequestOTP>(_onCustomerResetPasswordRequestOTP);
    on<CustomerAuthResetPasswordVerifyOTP>(_onCustomerResetPasswordVerifyOTP);
  }

  Future<void> _onCustomerAuthAppStarted(
    CustomerAuthAppStarted event,
    Emitter<CustomerAuthState> emit,
  ) async {
    if (_justLoggedOut) {
      _justLoggedOut = false;
      emit(CustomerAuthUnauthenticated());
      return;
    }

    emit(CustomerAuthChecking(message: 'Mengecek sesi login...'));

    try {
      // 1) cek token
      final token = await customerAuthRepository.getCustomerToken();
      if (token == null || token.isEmpty) {
        emit(CustomerAuthUnauthenticated());
        return;
      }

      // 2) cek last login time
      final lastLogin = await SessionTime.getCustomerLastLogin();

      // ✅ FIX: Jika token ada tapi lastLogin null, treat sebagai fresh session
      // Ini menangani race condition di mana token sudah disimpan tapi lastLogin belum
      if (lastLogin == null) {
        await SessionTime.setCustomerLastLoginNow();
        final user = await customerAuthRepository.tryAutoLogin();
        if (user != null) {
          emit(CustomerAuthAuthenticated(user));
        } else {
          emit(CustomerAuthUnauthenticated());
        }
        return;
      }

      final isFresh = SessionTime.isFresh(
        lastLogin,
        maxAge: const Duration(days: 1),
      );

      if (!isFresh) {
        emit(CustomerAuthUnauthenticated());
        return;
      }

      // 3) validasi token ke server
      final user = await customerAuthRepository.tryAutoLogin();
      if (user != null) {
        emit(CustomerAuthAuthenticated(user));
      } else {
        emit(CustomerAuthUnauthenticated());
      }
    } catch (e) {
      emit(CustomerAuthUnauthenticated());
    }
  }

  Future<void> _onCustomerLoginRequested(
    CustomerAuthLoginRequested event,
    Emitter<CustomerAuthState> emit,
  ) async {
    emit(CustomerAuthLoading());
    try {
      final User user = await customerAuthRepository.login(
        email: event.phone, // event.phone sekarang berisi email
        password: event.password,
      );
      _justLoggedOut = false;
      // ✅ FIX: Simpan last login time SEBELUM emit authenticated
      // Ini mencegah race condition saat navigasi ke dashboard
      await SessionTime.setCustomerLastLoginNow();
      emit(CustomerAuthAuthenticated(user));
    } catch (e) {
      // ✅ FIX: Cek apakah error karena /me gagal tapi user data tersedia
      // Jika error message mengandung "User tidak ditemukan setelah login",
      // coba ambil user data dari repository secara langsung
      if (e.toString().contains('User tidak ditemukan setelah login')) {
        try {
          final currentUser = await customerAuthRepository.getCurrentUser();
          if (currentUser != null) {
            _justLoggedOut = false;
            await SessionTime.setCustomerLastLoginNow();
            emit(CustomerAuthAuthenticated(currentUser));
            return;
          }
        } catch (_) {
          // Jika getCurrentUser juga gagal, lanjut ke error asli
        }
      }
      emit(CustomerAuthFailure(e.toString()));
    }
  }

  Future<void> _onCustomerRegisterRequested(
    CustomerAuthRegisterRequested event,
    Emitter<CustomerAuthState> emit,
  ) async {
    emit(CustomerAuthLoading());
    try {
      final user = await customerAuthRepository.register(
        name: event.name,
        username: event.username,
        email: event.email,
        phone: event.phone,
        password: event.password,
      );
      // ✅ FIX: Simpan last login time SEBELUM emit authenticated
      await SessionTime.setCustomerLastLoginNow();
      emit(CustomerAuthAuthenticated(user));
    } catch (e) {
      emit(CustomerAuthFailure(e.toString()));
    }
  }

  Future<void> _onCustomerLogoutRequested(
    CustomerLogoutRequested event,
    Emitter<CustomerAuthState> emit,
  ) async {
    await customerAuthRepository.logout();
    _justLoggedOut = true;
    emit(CustomerAuthUnauthenticated());
  }

  Future<void> _onCustomerChangePasswordRequested(
    CustomerAuthChangePasswordRequested event,
    Emitter<CustomerAuthState> emit,
  ) async {
    final currentUser = await customerAuthRepository.getCurrentUser();
    if (currentUser == null) {
      emit(
        const CustomerAuthPasswordChangeFailure(
          'Customer user data tidak ditemukan',
          null,
        ),
      );
      emit(CustomerAuthUnauthenticated());
      return;
    }

    try {
      await customerAuthRepository.changePassword(
        oldPassword: event.oldPassword,
        newPassword: event.newPassword,
        confirmNewPassword: event.confirmNewPassword,
      );

      // untuk ditangkap dialog
      emit(
        CustomerAuthPasswordChangeSuccess(
          'Password customer berhasil diubah',
          currentUser,
        ),
      );

      // ✅ PENTING: balikin ke authenticated biar dashboard gak loading
      emit(CustomerAuthAuthenticated(currentUser));
    } catch (e) {
      // untuk ditangkap dialog
      emit(CustomerAuthPasswordChangeFailure(e.toString(), currentUser));

      // ✅ PENTING: balikin ke authenticated biar dashboard gak loading
      emit(CustomerAuthAuthenticated(currentUser));
    }
  }

  Future<void> _onCustomerResetPasswordRequestOTP(
    CustomerAuthResetPasswordRequestOTP event,
    Emitter<CustomerAuthState> emit,
  ) async {
    emit(CustomerAuthLoading());
    try {
      await customerAuthRepository.resetPasswordRequestOTP(email: event.email);
      emit(CustomerAuthResetPasswordSuccess());
    } catch (e) {
      emit(CustomerAuthResetPasswordFailure(e.toString()));
    }
  }

  Future<void> _onCustomerResetPasswordVerifyOTP(
    CustomerAuthResetPasswordVerifyOTP event,
    Emitter<CustomerAuthState> emit,
  ) async {
    emit(CustomerAuthLoading());
    try {
      await customerAuthRepository.resetPasswordVerifyOTP(
        email: event.email,
        otp: event.otp,
        newPassword: event.newPassword,
      );
      emit(CustomerAuthResetPasswordSuccess());
    } catch (e) {
      emit(CustomerAuthResetPasswordFailure(e.toString()));
    }
  }
}
