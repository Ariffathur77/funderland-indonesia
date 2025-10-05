// import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
// import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
// import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';
// import 'package:funderland_indonesia/models/user_model.dart';
// import 'widgets/role_form_dialog.dart'; // Pastikan path ke dialog form Anda benar

// class LevelAksesContent extends StatefulWidget {
//   const LevelAksesContent({super.key});
//   @override
//   State<LevelAksesContent> createState() => _LevelAksesContentState();
// }

// class _LevelAksesContentState extends State<LevelAksesContent> {
//   // State lokal untuk menampung query pencarian
//   String _searchQuery = "";

//   @override
//   void initState() {
//     super.initState();
//     // Kirim event untuk memuat data saat halaman pertama kali dibuka
//     context.read<RoleManagementBloc>().add(LoadRolesAndPermissions());
//   }

//   void _showRoleDialog(BuildContext context, {RoleModel? role}) {
//     final bloc = context.read<RoleManagementBloc>();
//     final currentState = bloc.state;
//     if (currentState is RoleManagementLoaded) {
//       showDialog(
//         context: context,
//         barrierDismissible: false,
//         builder: (_) => BlocProvider.value(
//           value: bloc,
//           child: RoleFormDialog(
//             role: role,
//             allPermissions: currentState.allPermissions,
//           ),
//         ),
//       );
//     }
//   }

//   void _showDeleteConfirmation(BuildContext context, RoleModel role) {
//     showDialog(
//       context: context,
//       builder: (dialogContext) => AlertDialog(
//         title: const Text('Konfirmasi Hapus'),
//         content: Text('Apakah Anda yakin ingin menghapus role "${role.name}"?'),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.of(dialogContext).pop(),
//             child: const Text('Batal'),
//           ),
//           ElevatedButton(
//             style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
//             onPressed: () {
//               context.read<RoleManagementBloc>().add(
//                 DeleteRoleRequested(roleId: role.id),
//               );
//               Navigator.of(dialogContext).pop();
//             },
//             child: const Text('Hapus', style: TextStyle(color: Colors.white)),
//           ),
//         ],
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text("Manajemen Level Akses"),
//         backgroundColor: Colors.white,
//         elevation: 1,
//       ),
//       floatingActionButton: FloatingActionButton.extended(
//         onPressed: () => _showRoleDialog(context),
//         icon: const Icon(Icons.add),
//         label: const Text('Tambah Role'),
//       ),
//       body: Column(
//         children: [
//           // --- Search Bar ---
//           Padding(
//             padding: const EdgeInsets.all(16.0),
//             child: TextField(
//               decoration: InputDecoration(
//                 hintText: 'Cari nama role...',
//                 prefixIcon: const Icon(Icons.search),
//                 border: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//               ),
//               onChanged: (query) {
//                 setState(() {
//                   _searchQuery = query;
//                 });
//               },
//             ),
//           ),
//           // --- Daftar Role ---
//           Expanded(
//             child: BlocConsumer<RoleManagementBloc, RoleManagementState>(
//               listener: (context, state) {
//                 if (state is RoleManagementFailure) {
//                   final snackBar = SnackBar(
//                     elevation: 0,
//                     behavior: SnackBarBehavior.floating,
//                     backgroundColor: Colors.transparent,
//                     content: AwesomeSnackbarContent(
//                       title: 'Gagal!',
//                       message: state.error,
//                       contentType: ContentType.failure,
//                     ),
//                   );
//                   ScaffoldMessenger.of(context)
//                     ..hideCurrentSnackBar()
//                     ..showSnackBar(snackBar);
//                 } else if (state is RoleManagementActionSuccess) {
//                   final snackBar = SnackBar(
//                     elevation: 0,
//                     behavior: SnackBarBehavior.floating,
//                     backgroundColor: Colors.transparent,
//                     content: AwesomeSnackbarContent(
//                       title: 'Berhasil!',
//                       message: state.message,
//                       contentType: ContentType.success,
//                     ),
//                   );
//                   ScaffoldMessenger.of(context)
//                     ..hideCurrentSnackBar()
//                     ..showSnackBar(snackBar);
//                   // Muat ulang data setelah aksi (CUD) sukses
//                   context.read<RoleManagementBloc>().add(
//                     LoadRolesAndPermissions(),
//                   );
//                 }
//               },
//               buildWhen: (previous, current) =>
//                   current is! RoleManagementActionSuccess,
//               builder: (context, state) {
//                 if (state is RoleManagementLoading ||
//                     state is RoleManagementInitial) {
//                   return const Center(child: CircularProgressIndicator());
//                 }
//                 if (state is RoleManagementLoaded) {
//                   // Logika untuk filter pencarian
//                   final filteredRoles = state.roles.where((role) {
//                     return role.name.toLowerCase().contains(
//                       _searchQuery.toLowerCase(),
//                     );
//                   }).toList();

//                   if (filteredRoles.isEmpty) {
//                     return const Center(
//                       child: Text("Role tidak ditemukan atau belum ada."),
//                     );
//                   }

//                   return RefreshIndicator(
//                     onRefresh: () async {
//                       context.read<RoleManagementBloc>().add(
//                         LoadRolesAndPermissions(),
//                       );
//                     },
//                     child: ListView.builder(
//                       padding: const EdgeInsets.fromLTRB(
//                         16,
//                         0,
//                         16,
//                         96,
//                       ), // Padding untuk FAB
//                       itemCount: filteredRoles.length,
//                       itemBuilder: (context, index) {
//                         final role = filteredRoles[index];
//                         return Card(
//                           margin: const EdgeInsets.only(bottom: 12),
//                           elevation: 2,
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(12),
//                           ),
//                           child: ExpansionTile(
//                             title: Text(
//                               role.name,
//                               style: const TextStyle(
//                                 fontWeight: FontWeight.bold,
//                                 fontSize: 16,
//                               ),
//                             ),
//                             childrenPadding: const EdgeInsets.symmetric(
//                               horizontal: 16,
//                               vertical: 8,
//                             ),
//                             expandedAlignment: Alignment.topLeft,
//                             trailing: Row(
//                               mainAxisSize: MainAxisSize.min,
//                               children: [
//                                 IconButton(
//                                   icon: const Icon(
//                                     Icons.edit_outlined,
//                                     color: Colors.blueAccent,
//                                   ),
//                                   onPressed: () =>
//                                       _showRoleDialog(context, role: role),
//                                 ),
//                                 IconButton(
//                                   icon: const Icon(
//                                     Icons.delete_outline,
//                                     color: Colors.redAccent,
//                                   ),
//                                   onPressed: () =>
//                                       _showDeleteConfirmation(context, role),
//                                 ),
//                               ],
//                             ),
//                             children: [
//                               Wrap(
//                                 spacing: 8,
//                                 runSpacing: 4,
//                                 children: role.permissions
//                                     .map(
//                                       (p) => Chip(
//                                         label: Text(
//                                           p.name,
//                                           style: const TextStyle(fontSize: 12),
//                                         ),
//                                         backgroundColor: Colors.grey.shade200,
//                                       ),
//                                     )
//                                     .toList(),
//                               ),
//                             ],
//                           ),
//                         );
//                       },
//                     ),
//                   );
//                 }
//                 if (state is RoleManagementFailure) {
//                   return Center(
//                     child: Text(
//                       "Gagal memuat data:\n${state.error}",
//                       textAlign: TextAlign.center,
//                     ),
//                   );
//                 }
//                 return const SizedBox.shrink();
//               },
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
        icon: const Icon(Icons.add),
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
                          icon: const Icon(Icons.edit),
                          onPressed: () => _showRoleDialog(context, role: role),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete),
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
