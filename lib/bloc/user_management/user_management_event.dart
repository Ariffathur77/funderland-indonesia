import 'package:equatable/equatable.dart';

abstract class UserManagementEvent extends Equatable {
  const UserManagementEvent();

  @override
  List<Object?> get props => [];
}

class LoadUsers extends UserManagementEvent {}

class CreateUserRequested extends UserManagementEvent {
  final String name;
  final String username;
  final String email;
  final String phone;
  final String password;
  final int roleId;

  const CreateUserRequested({
    required this.name,
    required this.username,
    required this.email,
    required this.phone,
    required this.password,
    required this.roleId,
  });

  @override
  List<Object?> get props => [name, username, email, phone, password, roleId];
}

class UpdateUserRequested extends UserManagementEvent {
  final int userId;
  final String name;
  final String username;
  final String email;
  final String phone;
  final int? roleId;

  const UpdateUserRequested({
    required this.userId,
    required this.name,
    required this.username,
    required this.email,
    required this.phone,
    this.roleId,
  });

  @override
  List<Object?> get props => [userId, name, username, email, phone, roleId];
}

class DeleteUserRequested extends UserManagementEvent {
  final int userId;

  const DeleteUserRequested({required this.userId});

  @override
  List<Object?> get props => [userId];
}
