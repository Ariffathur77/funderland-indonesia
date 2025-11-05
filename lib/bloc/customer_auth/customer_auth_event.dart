import 'package:equatable/equatable.dart';

abstract class CustomerAuthEvent extends Equatable {
  const CustomerAuthEvent();
  @override
  List<Object?> get props => [];
}

class CustomerAuthAppStarted extends CustomerAuthEvent {}

class CustomerLogoutRequested extends CustomerAuthEvent {}

class CustomerAuthLoginRequested extends CustomerAuthEvent {
  final String phone;
  final String password;
  const CustomerAuthLoginRequested({
    required this.phone,
    required this.password,
  });
}

class CustomerAuthRegisterRequested extends CustomerAuthEvent {
  final String name;
  final String username;
  final String phone;
  final String email;
  final String password;

  const CustomerAuthRegisterRequested({
    required this.name,
    required this.username,
    required this.phone,
    required this.email,
    required this.password,
  });
}

class CustomerAuthChangePasswordRequested extends CustomerAuthEvent {
  final String oldPassword;
  final String newPassword;
  final String confirmNewPassword;

  const CustomerAuthChangePasswordRequested({
    required this.oldPassword,
    required this.newPassword,
    required this.confirmNewPassword,
  });

  @override
  List<Object?> get props => [oldPassword, newPassword, confirmNewPassword];
}
