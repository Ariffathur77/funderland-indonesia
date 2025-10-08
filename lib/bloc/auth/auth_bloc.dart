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

  Future<void> _onAuthAppStarted(
    AuthAppStarted event,
    Emitter<AuthState> emit,
  ) async {
    // No loading state - check session directly
    try {
      final user = await authRepository.tryAutoLogin().timeout(
        const Duration(seconds: 10), // Add timeout to prevent hanging
        onTimeout: () {
          print("Auto-login timed out, proceeding to login screen");
          return null;
        },
      );
      if (user != null) {
        emit(AuthAuthenticated(user));
      } else {
        emit(AuthUnauthenticated());
      }
    } catch (e) {
      print("Auto-login failed: $e");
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
        phone: event.phone,
        password: event.password,
      );
      print("=== LOGIN SUCCESS, USER: ${user.toJson()}");
      emit(AuthAuthenticated(user));
    } catch (e) {
      print("=== LOGIN FAILED: $e");
      emit(AuthFailure(e.toString()));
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
      emit(AuthFailure(e.toString()));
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
    // Get current user before password change
    final currentUser = await authRepository.getCurrentUser();
    if (currentUser == null) {
      // If no user data, emit failure
      emit(const AuthPasswordChangeFailure('User data tidak ditemukan', null));
      return;
    }

    // No loading state - handle directly with success/failure states
    try {
      await authRepository.changePassword(
        currentPassword: event.currentPassword,
        newPassword: event.newPassword,
      );
      emit(AuthPasswordChangeSuccess('Password berhasil diubah', currentUser));
    } catch (e) {
      emit(AuthPasswordChangeFailure(e.toString(), currentUser));
    }
  }
}
