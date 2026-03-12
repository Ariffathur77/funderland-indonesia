import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/repositories/auth_repository.dart';
import 'package:funderland_indonesia/models/login_response.dart';

import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository authRepository;

  // ✅ supaya AuthAppStarted aman dipanggil berkali-kali
  bool _bootstrapped = false;

  AuthBloc({required this.authRepository}) : super(AuthInitial()) {
    on<AuthAppStarted>(_onAuthAppStarted);
    on<AuthRestoreRequested>(_onAuthRestoreRequested); // ✅ baru
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<LogoutRequested>(_onLogoutRequested);
    on<AuthChangePasswordRequested>(_onChangePasswordRequested);
    on<RefreshCurrentUserRequested>(_onRefreshCurrentUserRequested);
    on<AuthResetPasswordSimpleRequested>(_onResetPasswordSimpleRequested);
  }

  String _cleanErr(Object e) {
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.replaceFirst('Exception: ', '') : s;
    // Kalau pakai ApiException yang toString() sudah message, ini aman juga.
  }

  Future<void> _onAuthAppStarted(
    AuthAppStarted event,
    Emitter<AuthState> emit,
  ) async {
    // ✅ kalau sudah authenticated, jangan di-override jadi unauthenticated
    if (state is AuthAuthenticated) return;

    // ✅ kalau bootstrap pernah selesai dan sekarang sudah unauthenticated/failure,
    // biarkan (jangan spam network lagi)
    if (_bootstrapped &&
        (state is AuthUnauthenticated || state is AuthFailure)) {
      return;
    }

    // ✅ tandai bootstrapping dimulai (biar tidak dobel request)
    _bootstrapped = true;

    try {
      final LoginResponse? res = await authRepository.tryAutoLogin().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          return null;
        },
      );

      if (res != null) {
        emit(AuthAuthenticated(user: res.user, token: res.token));
      } else {
        emit(AuthUnauthenticated());
      }
    } catch (e) {
      emit(AuthUnauthenticated());
    }
  }

  /// ✅ Handler untuk AuthRestoreRequested - selalu reset _bootstrapped dan retry
  Future<void> _onAuthRestoreRequested(
    AuthRestoreRequested event,
    Emitter<AuthState> emit,
  ) async {
    // ✅ kalau sudah authenticated, jangan di-override
    if (state is AuthAuthenticated) return;

    // ✅ selalu reset bootstrapped untuk force retry
    _bootstrapped = false;

    // ✅ tandai bootstrapping dimulai
    _bootstrapped = true;

    try {
      // ignore: avoid_print
      print('[AuthBloc] AuthRestoreRequested - starting auto login...');

      final LoginResponse? res = await authRepository.tryAutoLogin().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          // ignore: avoid_print
          print('[AuthBloc] tryAutoLogin timeout');
          return null;
        },
      );

      // ignore: avoid_print
      print(
        '[AuthBloc] tryAutoLogin result: ${res != null ? "SUCCESS" : "NULL"}',
      );

      if (res != null) {
        // ignore: avoid_print
        print(
          '[AuthBloc] Emitting AuthAuthenticated for user: ${res.user.name}',
        );
        emit(AuthAuthenticated(user: res.user, token: res.token));
      } else {
        // ignore: avoid_print
        print('[AuthBloc] Emitting AuthUnauthenticated - auto login failed');
        emit(AuthUnauthenticated());
      }
    } catch (e) {
      // ignore: avoid_print
      print('[AuthBloc] AuthRestoreRequested error: $e');
      emit(AuthUnauthenticated());
    }
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final LoginResponse res = await authRepository.login(
        username: event.username,
        password: event.password,
      );

      // ✅ setelah login manual berhasil, bootstrap dianggap sudah “beres”
      _bootstrapped = true;

      emit(AuthAuthenticated(user: res.user, token: res.token));
    } catch (e) {
      emit(AuthFailure(_cleanErr(e)));
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final LoginResponse res = await authRepository.register(
        name: event.name,
        username: event.username,
        email: event.email,
        phone: event.phone,
        password: event.password,
        roleId: event.roleId,
      );

      _bootstrapped = true;

      emit(AuthAuthenticated(user: res.user, token: res.token));
    } catch (e) {
      emit(AuthFailure(_cleanErr(e)));
    }
  }

  Future<void> _onLogoutRequested(
    LogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await authRepository.logout();
    } catch (_) {
      // ignore
    }

    // ✅ setelah logout, anggap bootstrap sudah selesai (status jelas)
    _bootstrapped = true;

    emit(AuthUnauthenticated());
  }

  Future<void> _onChangePasswordRequested(
    AuthChangePasswordRequested event,
    Emitter<AuthState> emit,
  ) async {
    final currentUser = await authRepository.getCurrentUser();
    if (currentUser == null) {
      emit(const AuthPasswordChangeFailure('User data tidak ditemukan', null));
      return;
    }

    emit(AuthLoading());

    try {
      await authRepository.changePassword(
        currentPassword: event.currentPassword,
        newPassword: event.newPassword,
      );

      await authRepository.forceLogoutLocal();

      _bootstrapped = true;

      emit(AuthPasswordChangeSuccess('Password berhasil diubah', currentUser));
      emit(AuthUnauthenticated());
    } catch (e) {
      emit(AuthPasswordChangeFailure(_cleanErr(e), currentUser));
    }
  }

  /// ✅ Handler untuk RefreshCurrentUserRequested - refresh user data dari backend
  Future<void> _onRefreshCurrentUserRequested(
    RefreshCurrentUserRequested event,
    Emitter<AuthState> emit,
  ) async {
    // ✅ Hanya bisa refresh kalau sudah authenticated
    if (state is! AuthAuthenticated) return;

    final currentState = state as AuthAuthenticated;

    try {
      // Panggil /auth/me untuk get data terbaru
      final updatedUser = await authRepository.refreshCurrentUser();

      // Emit state baru dengan user data terbaru
      emit(AuthAuthenticated(user: updatedUser, token: currentState.token));
    } catch (e) {
      //Kalau gagal, tetap pertahankan state yang lama
      //Tidak perlu emit error karena tidak critical
    }
  }

  Future<void> _onResetPasswordSimpleRequested(
    AuthResetPasswordSimpleRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      await authRepository.resetPasswordSimple(
        username: event.username,
        newPassword: event.newPassword,
      );

      emit(AuthResetPasswordSimpleSuccess());
    } catch (e) {
      emit(AuthResetPasswordSimpleFailure(_cleanErr(e)));
    }
  }
}
