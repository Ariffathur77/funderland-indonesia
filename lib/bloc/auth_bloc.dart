import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/auth_service.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthService authService;

  AuthBloc(this.authService) : super(AuthInitial()) {
    on<LoginRequested>((event, emit) async {
      emit(AuthLoading());
      try {
        final userData = await authService.loginUser(
          event.email,
          event.password,
        );
        emit(AuthSuccess(userData));
      } catch (e) {
        emit(AuthFailure(e.toString()));
      }
    });
  }
}
