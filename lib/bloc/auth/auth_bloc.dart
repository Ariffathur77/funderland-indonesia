import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/repositories/auth_repository.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository authRepository;

  AuthBloc({required this.authRepository}) : super(AuthInitial()) {
    on<AuthAppStarted>(_onAuthAppStarted);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<LogoutRequested>(_onLogoutRequested);
    on<AuthChangePasswordRequested>(_onChangePasswordRequested);
  }

  String _cleanErr(Object e) {
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.replaceFirst('Exception: ', '') : s;
  }

  Future<void> _onAuthAppStarted(
    AuthAppStarted event,
    Emitter<AuthState> emit,
  ) async {
    // Startup check harus silent (jangan bikin snackbar "Login gagal")
    try {
      final user = await authRepository.tryAutoLogin().timeout(
        const Duration(seconds: 10),
        onTimeout: () => null,
      );

      if (user != null) {
        emit(AuthAuthenticated(user));
      } else {
        emit(AuthUnauthenticated());
      }
    } catch (_) {
      // Silent fallback
      emit(AuthUnauthenticated());
    }
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final User user = await authRepository.login(
        username: event.username,
        password: event.password,
      );
      emit(AuthAuthenticated(user));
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
      final user = await authRepository.register(
        name: event.name,
        username: event.username,
        email: event.email,
        phone: event.phone,
        password: event.password,
        roleId: event.roleId,
      );
      emit(AuthAuthenticated(user));
    } catch (e) {
      emit(AuthFailure(_cleanErr(e)));
    }
  }

  Future<void> _onLogoutRequested(
    LogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await authRepository.logout();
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

      // ✅ PENTING: setelah password berubah, paksa logout lokal
      await authRepository.forceLogoutLocal();

      // Kamu bisa emit sukses dulu (buat snackbar), lalu unauthenticated.
      emit(AuthPasswordChangeSuccess('Password berhasil diubah', currentUser));

      // ✅ lalu lempar ke state unauth supaya app balik ke Login
      emit(AuthUnauthenticated());
    } catch (e) {
      emit(AuthPasswordChangeFailure(_cleanErr(e), currentUser));
    }
  }
}
