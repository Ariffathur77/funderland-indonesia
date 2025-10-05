// bloc/roles/role_management_state.dart

import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/login_response.dart'; // Impor file model Anda

abstract class RoleManagementState extends Equatable {
  const RoleManagementState();
  @override
  List<Object> get props => [];
}

/// State awal, sebelum ada aksi apapun.
class RoleManagementInitial extends RoleManagementState {}

/// State saat sedang memuat data dari API.
class RoleManagementLoading extends RoleManagementState {}

/// State saat data berhasil dimuat dan siap ditampilkan.
class RoleManagementLoaded extends RoleManagementState {
  final List<Role> roles;
  final List<Permission> allPermissions;

  const RoleManagementLoaded({
    required this.roles,
    required this.allPermissions,
  });

  @override
  List<Object> get props => [roles, allPermissions];
}

/// State sementara yang menandakan sebuah aksi (Create, Update, Delete) berhasil.
/// Digunakan oleh BlocListener untuk menampilkan notifikasi.
class RoleManagementActionSuccess extends RoleManagementState {
  final String message;
  const RoleManagementActionSuccess(this.message);
}

/// State saat terjadi kegagalan (misal: koneksi, error server).
class RoleManagementFailure extends RoleManagementState {
  final String error;
  const RoleManagementFailure(this.error);
}
