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
        phone: event.phone,
        password: event.password,
      );
      _justLoggedOut = false;
      await SessionTime.setCustomerLastLoginNow();
      emit(CustomerAuthAuthenticated(user));
    } catch (e) {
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
      return;
    }

    try {
      await customerAuthRepository.changePassword(
        oldPassword: event.oldPassword,
        newPassword: event.newPassword,
        confirmNewPassword: event.confirmNewPassword,
      );
      emit(
        CustomerAuthPasswordChangeSuccess(
          'Password customer berhasil diubah',
          currentUser,
        ),
      );
    } catch (e) {
      emit(CustomerAuthPasswordChangeFailure(e.toString(), currentUser));
    }
  }
}
