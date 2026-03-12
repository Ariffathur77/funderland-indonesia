import 'package:equatable/equatable.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AuthAppStarted extends AuthEvent {}

/// ✅ Event khusus untuk restore session (reset _bootstrapped flag)
class AuthRestoreRequested extends AuthEvent {}

class LogoutRequested extends AuthEvent {}

class AuthLoginRequested extends AuthEvent {
  final String username;
  final String password;
  const AuthLoginRequested({required this.username, required this.password});
}

class AuthRegisterRequested extends AuthEvent {
  final String name;
  final String username;
  final String phone;
  final String email;
  final String password;
  final int? roleId;

  const AuthRegisterRequested({
    required this.name,
    required this.username,
    required this.phone,
    required this.email,
    required this.password,
    this.roleId,
  });
}

class AuthChangePasswordRequested extends AuthEvent {
  final String currentPassword;
  final String newPassword;

  const AuthChangePasswordRequested({
    required this.currentPassword,
    required this.newPassword,
  });

  @override
  List<Object?> get props => [currentPassword, newPassword];
}

/// ✅ Event untuk refresh current user data (setelah update user)
class RefreshCurrentUserRequested extends AuthEvent {}

class AuthResetPasswordSimpleRequested extends AuthEvent {
  final String username;
  final String newPassword;

  const AuthResetPasswordSimpleRequested({
    required this.username,
    required this.newPassword,
  });

  @override
  List<Object?> get props => [username, newPassword];
}
