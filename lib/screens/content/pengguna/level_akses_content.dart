import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'widgets/role_form_dialog.dart';

class LevelAksesContent extends StatefulWidget {
  const LevelAksesContent({super.key});
  @override
  State<LevelAksesContent> createState() => _LevelAksesContentState();
}

class _LevelAksesContentState extends State<LevelAksesContent> {
  @override
  void initState() {
    super.initState();
    context.read<RoleManagementBloc>().add(LoadRolesAndPermissions());
  }

  void _showRoleDialog(BuildContext context, {Role? role}) {
    final bloc = context.read<RoleManagementBloc>();
    final currentState = bloc.state;
    if (currentState is RoleManagementLoaded) {
      showDialog(
        context: context,
        builder: (_) => BlocProvider.value(
          value: bloc,
          child: RoleFormDialog(
            role: role,
            allPermissions: currentState.allPermissions,
          ),
        ),
      );
    }
  }

  void _showDeleteConfirmation(BuildContext context, Role role) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Hapus'),
        content: Text('Hapus role "${role.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              context.read<RoleManagementBloc>().add(
                DeleteRoleRequested(roleId: role.id),
              );
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Manajemen Level Akses")),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showRoleDialog(context),
        icon: Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: const Icon(Icons.add),
        ),
        label: const Text('Tambah Role'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<RoleManagementBloc>().add(LoadRolesAndPermissions());
        },
        child: BlocConsumer<RoleManagementBloc, RoleManagementState>(
          listener: (context, state) {
            if (state is RoleManagementFailure) {
              final snackBar = SnackBar(
                elevation: 0,
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.transparent,
                content: AwesomeSnackbarContent(
                  title: 'Gagal!',
                  message: state.error,
                  contentType: ContentType.failure,
                ),
              );

              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(snackBar);
            } else if (state is RoleManagementActionSuccess) {
              final snackBar = SnackBar(
                elevation: 0,
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.transparent,
                content: AwesomeSnackbarContent(
                  title: 'Sukses!',
                  message: state.message,
                  contentType: ContentType.success,
                ),
              );

              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(snackBar);
            }
          },
          builder: (context, state) {
            if (state is RoleManagementLoading) {
              return const Center(child: CircularProgressIndicator());
            } else if (state is RoleManagementLoaded) {
              if (state.roles.isEmpty) {
                return const Center(child: Text('Tidak ada role'));
              }

              return ListView.builder(
                itemCount: state.roles.length,
                itemBuilder: (context, index) {
                  final role = state.roles[index];
                  return ListTile(
                    title: Text(role.name),
                    subtitle: Text(
                      role.permissions.map((p) => p.name).join(', '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: const Icon(Icons.edit),
                          ),
                          onPressed: () => _showRoleDialog(context, role: role),
                        ),
                        IconButton(
                          icon: Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: const Icon(Icons.delete),
                          ),
                          onPressed: () =>
                              _showDeleteConfirmation(context, role),
                        ),
                      ],
                    ),
                  );
                },
              );
            } else {
              return const Center(child: Text('Tidak ada data role'));
            }
          },
        ),
      ),
    );
  }
}
