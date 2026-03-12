import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/login_response.dart';

abstract class UserManagementState extends Equatable {
  const UserManagementState();

  @override
  List<Object?> get props => [];
}

class UserManagementInitial extends UserManagementState {
  const UserManagementInitial();
}

/// Loading untuk LOAD LIST (page-level)
class UserManagementLoading extends UserManagementState {
  const UserManagementLoading();
}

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

/// ✅ Loading khusus ACTION (create/update/delete) supaya list screen tidak ikut blank
class UserManagementActionLoading extends UserManagementState {
  const UserManagementActionLoading();
}

/// ✅ Failure khusus ACTION (create/update/delete) supaya list screen tidak ikut blank
class UserManagementActionFailure extends UserManagementState {
  final String error;

  const UserManagementActionFailure(this.error);

  @override
  List<Object?> get props => [error];
}

/// Failure page-level (kalau LoadUsers gagal dan memang tidak ada cache)
class UserManagementFailure extends UserManagementState {
  final String error;

  const UserManagementFailure(this.error);

  @override
  List<Object?> get props => [error];
}
