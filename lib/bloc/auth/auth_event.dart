// lib/bloc/auth_event.dart
part of 'auth_bloc.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object> get props => [];
}

class CheckAuthStatus extends AuthEvent {}

class RegisterButtonPressed extends AuthEvent {
  final String name;
  final String phone;
  final String email;
  final String password;

  const RegisterButtonPressed({
    required this.name,
    required this.phone,
    required this.email,
    required this.password,
  });

  @override
  List<Object> get props => [name, phone, email, password];
}

class LoginButtonPressed extends AuthEvent {
  final String phone;
  final String password;

  const LoginButtonPressed({required this.phone, required this.password});

  @override
  List<Object> get props => [phone, password];
}

class LogoutButtonPressed extends AuthEvent {}
