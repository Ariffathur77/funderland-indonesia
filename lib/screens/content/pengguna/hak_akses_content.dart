import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_bloc.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_event.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_state.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'widgets/user_form_dialog.dart';

class HakAksesContent extends StatefulWidget {
  const HakAksesContent({super.key});

  @override
  State<HakAksesContent> createState() => _HakAksesContentState();
}

class _HakAksesContentState extends State<HakAksesContent> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<UserManagementBloc>().add(LoadUsers());
    context.read<RoleManagementBloc>().add(LoadRolesAndPermissions());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showUserDialog(BuildContext context, {User? user}) {
    final bloc = context.read<UserManagementBloc>();
    showDialog(
      context: context,
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: UserFormDialog(user: user),
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, User user) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Hapus'),
        content: Text('Hapus user "${user.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              context.read<UserManagementBloc>().add(
                DeleteUserRequested(userId: user.id),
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
      appBar: AppBar(title: const Text("Manajemen User")),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showUserDialog(context),
        icon: Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: const Icon(Icons.add),
        ),
        label: const Text('Tambah User'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<UserManagementBloc>().add(LoadUsers());
        },
        child: BlocConsumer<UserManagementBloc, UserManagementState>(
          listener: (context, state) {
            if (state is UserManagementFailure) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  elevation: 0,
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: Colors.transparent,
                  content: AwesomeSnackbarContent(
                    title: 'Gagal!',
                    message: state.error,
                    contentType: ContentType.failure,
                  ),
                ),
              );
            } else if (state is UserManagementActionSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  elevation: 0,
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: Colors.transparent,
                  content: AwesomeSnackbarContent(
                    title: 'Sukses!',
                    message: state.message,
                    contentType: ContentType.success,
                  ),
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is UserManagementLoading) {
              return const Center(child: CircularProgressIndicator());
            } else if (state is UserManagementLoaded) {
              if (state.users.isEmpty) {
                return const Center(child: Text('Tidak ada user'));
              }

              final filteredUsers = state.users.where((user) {
                final query = _searchController.text.toLowerCase();
                return user.name.toLowerCase().contains(query) ||
                    user.username.toLowerCase().contains(query) ||
                    user.email.toLowerCase().contains(query) ||
                    user.role.name.toLowerCase().contains(query);
              }).toList();

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Cari user...',
                        prefixIcon: Shimmer.fromColors(
                          baseColor: Colors.grey[300]!,
                          highlightColor: Colors.grey[100]!,
                          child: Icon(Icons.search),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (value) => setState(() {}),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filteredUsers.length,
                      itemBuilder: (context, index) {
                        final user = filteredUsers[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: ListTile(
                            title: Text(user.name),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Username: ${user.username}'),
                                Text('Email: ${user.email}'),
                                Text('Role: ${user.role.name}'),
                                Text(
                                  'Status: ${user.isActive ? 'Aktif' : 'Tidak Aktif'}',
                                ),
                              ],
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
                                  onPressed: () =>
                                      _showUserDialog(context, user: user),
                                ),
                                IconButton(
                                  icon: Shimmer.fromColors(
                                    baseColor: Colors.grey[300]!,
                                    highlightColor: Colors.grey[100]!,
                                    child: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
                                  ),
                                  onPressed: () =>
                                      _showDeleteConfirmation(context, user),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            } else {
              return const Center(child: Text('Tidak ada data user'));
            }
          },
        ),
      ),
    );
  }
}
