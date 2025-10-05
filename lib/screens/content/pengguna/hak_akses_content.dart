// // lib/screens/hak_akses/hak_akses_content.dart
// import 'dart:async';
// import 'package:flutter/material.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:funderland_indonesia/api/api_service.dart';
// import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
// import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
// import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
// import 'package:funderland_indonesia/bloc/user_event_access/user_event_access_bloc.dart';
// import 'package:funderland_indonesia/bloc/user_event_access/user_event_access_event.dart';
// import 'package:funderland_indonesia/bloc/user_event_access/user_event_access_state.dart';
// import 'package:funderland_indonesia/bloc/role_management/role_management_bloc.dart';
// import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
// import 'package:funderland_indonesia/models/user.dart';
// import 'package:funderland_indonesia/models/event_location.dart';
// import 'package:google_fonts/google_fonts.dart';

// class HakAksesContent extends StatefulWidget {
//   const HakAksesContent({super.key});

//   @override
//   State<HakAksesContent> createState() => _HakAksesContentState();
// }

// class _HakAksesContentState extends State<HakAksesContent> {
//   List<UserEventAccess> _masterList = [];
//   List<UserEventAccess> _displayedUsers = [];
//   int? _sortColumnIndex;
//   bool _isAscending = true;
//   final TextEditingController _searchController = TextEditingController();
//   late final StreamSubscription authSub;

//   @override
//   void initState() {
//     super.initState();
//     _searchController.addListener(_filterUsers);

//     authSub = context.read<AuthBloc>().stream.listen((state) async {
//       if (!mounted) return;
//       if (state is Unauthenticated) {
//         Navigator.of(context).pushReplacementNamed('/login');
//       }
//     });

//     context.read<UserEventAccessBloc>().add(LoadUserAccess());
//     context.read<RoleManagementBloc>().add(LoadRoleData());
//     context.read<AuthBloc>().add(
//       LoadAllUsers(),
//     ); // pastikan di AuthBloc ada state users
//     context.read<EventLocationBloc>().add(LoadLocationData());
//   }

//   @override
//   void dispose() {
//     _searchController.removeListener(_filterUsers);
//     _searchController.dispose();
//     authSub.cancel();
//     super.dispose();
//   }

//   void _filterUsers() {
//     final query = _searchController.text.toLowerCase();
//     setState(() {
//       _displayedUsers = _masterList
//           .where(
//             (user) =>
//                 (user.userName ?? '').toLowerCase().contains(query) ||
//                 (user.roleName ?? '').toLowerCase().contains(query) ||
//                 (user.locationName ?? '').toLowerCase().contains(query),
//           )
//           .toList();
//       _sortDisplayedUsers();
//     });
//   }

//   void _sortDisplayedUsers() {
//     if (_sortColumnIndex == null) return;
//     _displayedUsers.sort((a, b) {
//       int result = 0;
//       switch (_sortColumnIndex) {
//         case 0:
//           result = a.id.compareTo(b.id);
//           break;
//         case 1:
//           result = (a.userName ?? '').compareTo(b.userName ?? '');
//           break;
//         case 2:
//           result = (a.roleName ?? '').compareTo(b.roleName ?? '');
//           break;
//         case 3:
//           result = (a.locationName ?? '').compareTo(b.locationName ?? '');
//           break;
//       }
//       return _isAscending ? result : -result;
//     });
//   }

//   void _onSort(int columnIndex, bool ascending) {
//     setState(() {
//       _sortColumnIndex = columnIndex;
//       _isAscending = ascending;
//       _sortDisplayedUsers();
//     });
//   }

//   void _showFormDialog({UserEventAccess? access}) {
//     showDialog(
//       context: context,
//       builder: (ctx) {
//         return BlocProvider.value(
//           value: context.read<UserEventAccessBloc>(),
//           child: HakAksesFormDialog(initialAccess: access),
//         );
//       },
//     );
//   }

//   void _showDeleteConfirmationDialog(int accessId) {
//     showDialog(
//       context: context,
//       builder: (ctx) => AlertDialog(
//         title: const Text('Konfirmasi Hapus'),
//         content: const Text('Apakah Anda yakin ingin menghapus hak akses ini?'),
//         actions: [
//           TextButton(
//             child: const Text('Batal'),
//             onPressed: () => Navigator.of(ctx).pop(),
//           ),
//           TextButton(
//             child: const Text('Hapus', style: TextStyle(color: Colors.red)),
//             onPressed: () {
//               context.read<UserEventAccessBloc>().add(
//                 DeleteUserEventAccess(accessId),
//               );
//               Navigator.of(ctx).pop();
//             },
//           ),
//         ],
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return BlocListener<UserEventAccessBloc, UserEventAccessState>(
//       listener: (context, state) {
//         if (state is UserEventAccessError) {
//           if (state.message.contains("Sesi habis")) {
//             context.read<AuthBloc>().add(LogoutButtonPressed());
//           } else {
//             ScaffoldMessenger.of(context)
//               ..hideCurrentSnackBar()
//               ..showSnackBar(
//                 SnackBar(
//                   content: Text(state.message),
//                   backgroundColor: Colors.red,
//                 ),
//               );
//           }
//         }
//         if (state is UserEventAccessLoaded) {
//           _masterList = state.accesses;
//           _displayedUsers = List.from(_masterList);
//           _sortDisplayedUsers();
//         }
//       },
//       child: LayoutBuilder(
//         builder: (context, constraints) {
//           final isDesktop = constraints.maxWidth > 950;
//           return SingleChildScrollView(
//             padding: EdgeInsets.symmetric(
//               vertical: 24,
//               horizontal: isDesktop ? 40 : 24,
//             ),
//             child: isDesktop ? _buildDesktopCard() : _buildMobileView(),
//           );
//         },
//       ),
//     );
//   }

//   Widget _buildDesktopCard() {
//     return Container(
//       padding: const EdgeInsets.all(24.0),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(12),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               Text(
//                 'Hak Akses',
//                 style: GoogleFonts.poppins(
//                   fontSize: 24,
//                   fontWeight: FontWeight.bold,
//                 ),
//               ),
//               const Spacer(),
//               SizedBox(
//                 width: 280,
//                 child: TextField(
//                   controller: _searchController,
//                   decoration: const InputDecoration(
//                     hintText: 'Cari pengguna...',
//                   ),
//                 ),
//               ),
//               const SizedBox(width: 16),
//               ElevatedButton.icon(
//                 icon: const Icon(Icons.add, size: 18),
//                 label: const Text('Add User'),
//                 onPressed: () => _showFormDialog(),
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),
//           _buildDesktopTable(),
//         ],
//       ),
//     );
//   }

//   Widget _buildDesktopTable() {
//     return SizedBox(
//       width: double.infinity,
//       child: DataTable(
//         sortColumnIndex: _sortColumnIndex,
//         sortAscending: _isAscending,
//         columns: [
//           DataColumn(label: const Text('ID'), numeric: true, onSort: _onSort),
//           DataColumn(label: const Text('USERNAME'), onSort: _onSort),
//           DataColumn(label: const Text('ROLE'), onSort: _onSort),
//           DataColumn(label: const Text('LOKASI'), onSort: _onSort),
//           const DataColumn(label: Text('AKSI')),
//         ],
//         rows: _displayedUsers
//             .map(
//               (user) => DataRow(
//                 cells: [
//                   DataCell(Text(user.id.toString())),
//                   DataCell(Text(user.userName ?? '')),
//                   DataCell(Text(user.roleName ?? '')),
//                   DataCell(Text(user.locationName ?? '')),
//                   DataCell(
//                     Row(
//                       children: [
//                         IconButton(
//                           icon: const Icon(Icons.edit_outlined),
//                           onPressed: () => _showFormDialog(access: user),
//                         ),
//                         IconButton(
//                           icon: const Icon(
//                             Icons.delete_outline,
//                             color: Colors.redAccent,
//                           ),
//                           onPressed: () =>
//                               _showDeleteConfirmationDialog(user.id),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ],
//               ),
//             )
//             .toList(),
//       ),
//     );
//   }

//   Widget _buildMobileView() {
//     if (_displayedUsers.isEmpty)
//       return const Center(child: Text("Tidak ada data hak akses"));
//     return ListView.builder(
//       shrinkWrap: true,
//       physics: const NeverScrollableScrollPhysics(),
//       itemCount: _displayedUsers.length,
//       itemBuilder: (context, index) {
//         final user = _displayedUsers[index];
//         return Card(
//           margin: const EdgeInsets.symmetric(vertical: 8.0),
//           child: ListTile(
//             title: Text(user.userName ?? ''),
//             subtitle: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text("Role: ${user.roleName ?? ''}"),
//                 Text("Lokasi: ${user.locationName ?? ''}"),
//               ],
//             ),
//             trailing: Row(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 IconButton(
//                   icon: const Icon(Icons.edit_outlined),
//                   onPressed: () => _showFormDialog(access: user),
//                 ),
//                 IconButton(
//                   icon: const Icon(
//                     Icons.delete_outline,
//                     color: Colors.redAccent,
//                   ),
//                   onPressed: () => _showDeleteConfirmationDialog(user.id),
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }
// }

// // ==========================================================
// // FORM DIALOG
// // ==========================================================
// class HakAksesFormDialog extends StatefulWidget {
//   final UserEventAccess? initialAccess;
//   const HakAksesFormDialog({super.key, this.initialAccess});

//   @override
//   State<HakAksesFormDialog> createState() => _HakAksesFormDialogState();
// }

// class _HakAksesFormDialogState extends State<HakAksesFormDialog> {
//   final _formKey = GlobalKey<FormState>();
//   int? _selectedUserId;
//   int? _selectedRoleId;
//   int? _selectedLocationId;

//   @override
//   void initState() {
//     super.initState();
//     if (widget.initialAccess != null) {
//       _selectedUserId = widget.initialAccess!.userId;
//       _selectedRoleId = widget.initialAccess!.roleId;
//       _selectedLocationId = widget.initialAccess!.locationId;
//     }
//   }

//   void _onSubmit() {
//     if (!_formKey.currentState!.validate()) return;

//     final bloc = context.read<UserEventAccessBloc>();
//     if (widget.initialAccess != null) {
//       bloc.add(
//         UpdateUserEventAccess(
//           accessId: widget.initialAccess!.id,
//           userId: _selectedUserId!,
//           roleId: _selectedRoleId!,
//           locationId: _selectedLocationId!,
//         ),
//       );
//     } else {
//       bloc.add(
//         AssignUserEventAccess(
//           userId: _selectedUserId!,
//           roleId: _selectedRoleId!,
//           locationId: _selectedLocationId!,
//         ),
//       );
//     }
//     Navigator.of(context).pop();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return AlertDialog(
//       title: Text(
//         widget.initialAccess != null ? "Edit Hak Akses" : "Tambah Hak Akses",
//       ),
//       content: BlocBuilder<RoleManagementBloc, RoleManagementState>(
//         builder: (context, roleState) {
//           final roles = roleState is RoleManagementLoaded
//               ? roleState.roles
//               : <Role>[];
//           return BlocBuilder<EventLocationBloc, EventLocationState>(
//             builder: (context, locState) {
//               final locations = locState is LocationLoaded
//                   ? locState.locations
//                   : <EventLocation>[];

//               return BlocBuilder<AuthBloc, AuthState>(
//                 builder: (context, authState) {
//                   final users = authState is AuthLoaded
//                       ? authState.users
//                       : <User>[];
//                   return Form(
//                     key: _formKey,
//                     child: SizedBox(
//                       width: 350,
//                       child: Column(
//                         mainAxisSize: MainAxisSize.min,
//                         children: [
//                           DropdownButtonFormField<int>(
//                             value: _selectedUserId,
//                             items: users
//                                 .map(
//                                   (u) => DropdownMenuItem(
//                                     value: u.id,
//                                     child: Text(u.name),
//                                   ),
//                                 )
//                                 .toList(),
//                             onChanged: (v) =>
//                                 setState(() => _selectedUserId = v),
//                             decoration: const InputDecoration(
//                               labelText: 'User',
//                             ),
//                             validator: (v) => v == null ? 'Pilih user' : null,
//                           ),
//                           DropdownButtonFormField<int>(
//                             value: _selectedRoleId,
//                             items: roles
//                                 .map(
//                                   (r) => DropdownMenuItem(
//                                     value: r.id,
//                                     child: Text(r.name),
//                                   ),
//                                 )
//                                 .toList(),
//                             onChanged: (v) =>
//                                 setState(() => _selectedRoleId = v),
//                             decoration: const InputDecoration(
//                               labelText: 'Role',
//                             ),
//                             validator: (v) => v == null ? 'Pilih role' : null,
//                           ),
//                           DropdownButtonFormField<int>(
//                             value: _selectedLocationId,
//                             items: locations
//                                 .map(
//                                   (l) => DropdownMenuItem(
//                                     value: l.id,
//                                     child: Text(l.name),
//                                   ),
//                                 )
//                                 .toList(),
//                             onChanged: (v) =>
//                                 setState(() => _selectedLocationId = v),
//                             decoration: const InputDecoration(
//                               labelText: 'Lokasi',
//                             ),
//                             validator: (v) => v == null ? 'Pilih lokasi' : null,
//                           ),
//                         ],
//                       ),
//                     ),
//                   );
//                 },
//               );
//             },
//           );
//         },
//       ),
//       actions: [
//         TextButton(
//           onPressed: () => Navigator.of(context).pop(),
//           child: const Text('Batal'),
//         ),
//         ElevatedButton(onPressed: _onSubmit, child: const Text('Simpan')),
//       ],
//     );
//   }
// }

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
        icon: const Icon(Icons.add),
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
                      decoration: const InputDecoration(
                        hintText: 'Cari user...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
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
                                  icon: const Icon(Icons.edit),
                                  onPressed: () =>
                                      _showUserDialog(context, user: user),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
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
