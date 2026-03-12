import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/login_response.dart';

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthUnauthenticated extends AuthState {}

class AuthAuthenticated extends AuthState {
  final User user;
  final String token;

  const AuthAuthenticated({required this.user, required this.token});

  @override
  List<Object?> get props => [user, token];
}

class AuthFailure extends AuthState {
  final String error;
  const AuthFailure(this.error);
}

class AuthPasswordChangeSuccess extends AuthState {
  final String message;
  final User? user; // Add user data (nullable)
  const AuthPasswordChangeSuccess(this.message, this.user);
}

class AuthPasswordChangeFailure extends AuthState {
  final String error;
  final User? user; // Add user data (nullable)
  const AuthPasswordChangeFailure(this.error, this.user);
}

class AuthResetPasswordSimpleSuccess extends AuthState {}

class AuthResetPasswordSimpleFailure extends AuthState {
  final String error;
  AuthResetPasswordSimpleFailure(this.error);
}
