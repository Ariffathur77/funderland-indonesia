import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/login_response.dart';

abstract class UserManagementState extends Equatable {
  const UserManagementState();

  @override
  List<Object?> get props => [];
}

class UserManagementInitial extends UserManagementState {}

class UserManagementLoading extends UserManagementState {}

class UserManagementLoaded extends UserManagementState {
  final List<User> users;

  const UserManagementLoaded({required this.users});

  @override
  List<Object?> get props => [users];
}

class UserManagementActionSuccess extends UserManagementState {
  final String message;

  const UserManagementActionSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

class UserManagementFailure extends UserManagementState {
  final String error;

  const UserManagementFailure(this.error);

  @override
  List<Object?> get props => [error];
}
