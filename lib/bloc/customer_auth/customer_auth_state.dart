import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/login_response.dart';

abstract class CustomerAuthState extends Equatable {
  const CustomerAuthState();
  @override
  List<Object?> get props => [];
}

class CustomerAuthInitial extends CustomerAuthState {}

class CustomerAuthLoading extends CustomerAuthState {}

class CustomerAuthUnauthenticated extends CustomerAuthState {}

class CustomerAuthAuthenticated extends CustomerAuthState {
  final User user;
  const CustomerAuthAuthenticated(this.user);
  @override
  List<Object?> get props => [user];
}

class CustomerAuthFailure extends CustomerAuthState {
  final String error;
  const CustomerAuthFailure(this.error);
}

class CustomerAuthPasswordChangeSuccess extends CustomerAuthState {
  final String message;
  final User? user;
  const CustomerAuthPasswordChangeSuccess(this.message, this.user);
}

class CustomerAuthPasswordChangeFailure extends CustomerAuthState {
  final String error;
  final User? user;
  const CustomerAuthPasswordChangeFailure(this.error, this.user);
}
