// lib/bloc/auth_bloc.dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../api/api_service.dart';
import '../models/user.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final ApiService apiService;

  AuthBloc({required this.apiService}) : super(AuthInitial()) {
    on<RegisterButtonPressed>(_onRegisterButtonPressed);
    on<LoginButtonPressed>(_onLoginButtonPressed);
    on<LogoutButtonPressed>(_onLogoutButtonPressed);
  }

  void _onRegisterButtonPressed(
    RegisterButtonPressed event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final newUser = await apiService.register(
        event.name,
        event.phone,
        event.email,
        event.password,
      );
      emit(AuthSuccess(user: newUser));
    } catch (e) {
      emit(AuthFailure(error: e.toString()));
    }
  }

  void _onLoginButtonPressed(
    LoginButtonPressed event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      // Panggil apiService.login yang sekarang mengembalikan User
      final user = await apiService.login(event.phone, event.password);
      // Emit state sukses dengan membawa data user
      emit(LoginSuccess(user: user));
    } catch (e) {
      emit(AuthFailure(error: e.toString()));
    }
  }

  void _onLogoutButtonPressed(
    LogoutButtonPressed event,
    Emitter<AuthState> emit,
  ) async {
    // Keluarkan state loading untuk memberi feedback visual
    emit(AuthLoading());
    try {
      // Panggil fungsi untuk menghapus token
      await apiService.deleteToken();
      // Jika berhasil, keluarkan state logged out
      emit(AuthLoggedOut());
    } catch (e) {
      // Jika ada error saat proses hapus token
      emit(AuthFailure(error: e.toString()));
    }
  }
}
