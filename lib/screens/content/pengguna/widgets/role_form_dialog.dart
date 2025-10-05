// screens/content/pengguna/role_form_dialog.dart
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';
import 'package:funderland_indonesia/models/login_response.dart'; // Role & Permission ada di sini

class RoleFormDialog extends StatefulWidget {
  final Role? role;
  final List<Permission> allPermissions;

  const RoleFormDialog({super.key, this.role, required this.allPermissions});

  @override
  State<RoleFormDialog> createState() => _RoleFormDialogState();
}

class _RoleFormDialogState extends State<RoleFormDialog> {
  late final TextEditingController _nameController;
  late final Set<int> _selectedPermissionIds;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.role?.name ?? "");
    _selectedPermissionIds =
        widget.role?.permissions.map((p) => p.id).toSet() ?? {};
  }

  void _submit(BuildContext context) {
    if (_nameController.text.trim().isEmpty) return;

    final bloc = context.read<RoleManagementBloc>();
    if (widget.role == null) {
      bloc.add(
        CreateRoleRequested(
          name: _nameController.text.trim(),
          permissionIds: _selectedPermissionIds.toList(),
        ),
      );
    } else {
      bloc.add(
        UpdateRoleRequested(
          roleId: widget.role!.id,
          name: _nameController.text.trim(),
          permissionIds: _selectedPermissionIds.toList(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Kelompokkan permission berdasarkan group
    final groupedPermissions = <String, List<Permission>>{};
    for (var p in widget.allPermissions) {
      (groupedPermissions[p.group] ??= []).add(p);
    }

    return BlocListener<RoleManagementBloc, RoleManagementState>(
      listener: (context, state) {
        if (state is RoleManagementActionSuccess) {
          Navigator.of(context).pop(); // Tutup dialog
        } else if (state is RoleManagementFailure) {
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
        }
      },
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.role == null ? "Tambah Role Baru" : "Edit Role",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: "Nama Role",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  "Permissions",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const Divider(),
                ...groupedPermissions.entries.map((entry) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 16.0, bottom: 8.0),
                        child: Text(
                          entry.key,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: entry.value.map((permission) {
                          final isSelected = _selectedPermissionIds.contains(
                            permission.id,
                          );
                          return FilterChip(
                            label: Text(permission.name),
                            selected: isSelected,
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedPermissionIds.add(permission.id);
                                } else {
                                  _selectedPermissionIds.remove(permission.id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text("Batal"),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => _submit(context),
                      child: Text(widget.role == null ? "Simpan" : "Update"),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
