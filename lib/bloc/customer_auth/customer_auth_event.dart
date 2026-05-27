import 'package:equatable/equatable.dart';

abstract class CustomerAuthEvent extends Equatable {
  const CustomerAuthEvent();
  @override
  List<Object?> get props => [];
}

class CustomerAuthAppStarted extends CustomerAuthEvent {}

class CustomerLogoutRequested extends CustomerAuthEvent {}

class CustomerAuthLoginRequested extends CustomerAuthEvent {
  final String identifier; // email atau nomor telepon
  final String password;

  const CustomerAuthLoginRequested({
    required this.identifier,
    required this.password,
  });

  @override
  List<Object?> get props => [identifier, password];
}

class CustomerAuthRegisterRequested extends CustomerAuthEvent {
  final String name;
  final String username;
  final String? email; // opsional
  final String? phone; // opsional
  final String password;

  const CustomerAuthRegisterRequested({
    required this.name,
    required this.username,
    this.email,
    this.phone,
    required this.password,
  });

  @override
  List<Object?> get props => [name, username, email, phone, password];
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

// Reset password flow: request OTP -> verify OTP + new password
class CustomerAuthResetPasswordRequestOTP extends CustomerAuthEvent {
  final String? email;
  final String? phone;

  const CustomerAuthResetPasswordRequestOTP({this.email, this.phone})
      : assert(email != null || phone != null,
            'email atau phone harus diisi');

  @override
  List<Object?> get props => [email, phone];
}

class CustomerAuthResetPasswordVerifyOTP extends CustomerAuthEvent {
  final String? email;
  final String? phone;
  final String otp;
  final String newPassword;

  const CustomerAuthResetPasswordVerifyOTP({
    this.email,
    this.phone,
    required this.otp,
    required this.newPassword,
  }) : assert(email != null || phone != null,
            'email atau phone harus diisi');

  @override
  List<Object?> get props => [email, phone, otp, newPassword];
}
