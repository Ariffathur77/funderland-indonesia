// bloc/roles/role_management_event.dart

import 'package:equatable/equatable.dart';

abstract class RoleManagementEvent extends Equatable {
  const RoleManagementEvent();
  @override
  List<Object> get props => [];
}

/// Event untuk memuat data awal (daftar role dan semua permission) dari API.
class LoadRolesAndPermissions extends RoleManagementEvent {}

/// Event untuk membuat role baru.
class CreateRoleRequested extends RoleManagementEvent {
  final String name;
  final List<int> permissionIds;

  const CreateRoleRequested({required this.name, required this.permissionIds});

  @override
  List<Object> get props => [name, permissionIds];
}

/// Event untuk mengupdate role yang sudah ada.
class UpdateRoleRequested extends RoleManagementEvent {
  final int roleId;
  final String name;
  final List<int> permissionIds;

  const UpdateRoleRequested({
    required this.roleId,
    required this.name,
    required this.permissionIds,
  });

  @override
  List<Object> get props => [roleId, name, permissionIds];
}

/// Event untuk menghapus role.
class DeleteRoleRequested extends RoleManagementEvent {
  final int roleId;
  const DeleteRoleRequested({required this.roleId});

  @override
  List<Object> get props => [roleId];
}
