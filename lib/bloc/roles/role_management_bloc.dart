// bloc/roles/role_management_bloc.dart

import 'package:flutter_bloc/flutter_bloc.dart';
import 'role_management_event.dart';
import 'role_management_state.dart';
import '../../repositories/role_repository.dart';

class RoleManagementBloc
    extends Bloc<RoleManagementEvent, RoleManagementState> {
  final RoleRepository roleRepository;

  RoleManagementBloc({required this.roleRepository})
    : super(RoleManagementInitial()) {
    on<LoadRolesAndPermissions>(_onLoadData);
    on<CreateRoleRequested>(_onCreateRole);
    on<UpdateRoleRequested>(_onUpdateRole);
    on<DeleteRoleRequested>(_onDeleteRole);
  }

  Future<void> _onLoadData(event, Emitter<RoleManagementState> emit) async {
    if (state is! RoleManagementLoaded) emit(RoleManagementLoading());
    try {
      final data = await roleRepository.getRolesAndPermissions();
      emit(
        RoleManagementLoaded(
          roles: data.roles,
          allPermissions: data.allPermissions,
        ),
      );
    } catch (e) {
      emit(RoleManagementFailure(e.toString()));
    }
  }

  Future<void> _onCreateRole(
    CreateRoleRequested event,
    Emitter<RoleManagementState> emit,
  ) async {
    emit(RoleManagementLoading());
    try {
      await roleRepository.createRole(
        name: event.name,
        permissionIds: event.permissionIds,
      );
      // Emit success state for snackbar notification first
      emit(const RoleManagementActionSuccess("Role berhasil dibuat"));

      // Then reload data
      final data = await roleRepository.getRolesAndPermissions();
      emit(
        RoleManagementLoaded(
          roles: data.roles,
          allPermissions: data.allPermissions,
        ),
      );
    } catch (e) {
      emit(RoleManagementFailure(e.toString()));
    }
  }

  Future<void> _onUpdateRole(
    UpdateRoleRequested event,
    Emitter<RoleManagementState> emit,
  ) async {
    emit(RoleManagementLoading());
    try {
      await roleRepository.updateRole(
        roleId: event.roleId,
        name: event.name,
        permissionIds: event.permissionIds,
      );
      // Emit success state for snackbar notification first
      emit(const RoleManagementActionSuccess("Role berhasil diupdate"));

      // Then reload data
      final data = await roleRepository.getRolesAndPermissions();
      emit(
        RoleManagementLoaded(
          roles: data.roles,
          allPermissions: data.allPermissions,
        ),
      );
    } catch (e) {
      emit(RoleManagementFailure(e.toString()));
    }
  }

  Future<void> _onDeleteRole(
    DeleteRoleRequested event,
    Emitter<RoleManagementState> emit,
  ) async {
    emit(RoleManagementLoading());
    try {
      await roleRepository.deleteRole(roleId: event.roleId);
      // Emit success state for snackbar notification first
      emit(const RoleManagementActionSuccess("Role berhasil dihapus"));

      // Then reload data
      final data = await roleRepository.getRolesAndPermissions();
      emit(
        RoleManagementLoaded(
          roles: data.roles,
          allPermissions: data.allPermissions,
        ),
      );
    } catch (e) {
      emit(RoleManagementFailure(e.toString()));
    }
  }
}
