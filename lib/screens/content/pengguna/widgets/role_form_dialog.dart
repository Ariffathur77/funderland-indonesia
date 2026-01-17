// screens/content/pengguna/role_form_dialog.dart
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';
import 'package:funderland_indonesia/models/login_response.dart'; // Role & Permission

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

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

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit(BuildContext context) {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final bloc = context.read<RoleManagementBloc>();

    if (widget.role == null) {
      bloc.add(
        CreateRoleRequested(
          name: name,
          permissionIds: _selectedPermissionIds.toList(),
        ),
      );
    } else {
      bloc.add(
        UpdateRoleRequested(
          roleId: widget.role!.id,
          name: name,
          permissionIds: _selectedPermissionIds.toList(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    // ✅ group permission by group name
    final groupedPermissions = <String, List<Permission>>{};
    for (final p in widget.allPermissions) {
      final g = (p.group).toString().trim().isEmpty ? 'Lainnya' : p.group;
      (groupedPermissions[g] ??= []).add(p);
    }

    // sort groups + sort permissions by name
    final groupEntries = groupedPermissions.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    for (final e in groupEntries) {
      e.value.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    }

    final title = widget.role == null ? "Tambah Role Baru" : "Edit Role";
    final subtitle = widget.role == null
        ? "Buat role dan pilih permission yang dibutuhkan."
        : "Perbarui nama role dan permission.";

    // dialog sizing
    final double maxDialogWidth = isDesktop ? 680 : 740;

    return BlocListener<RoleManagementBloc, RoleManagementState>(
      listener: (context, state) {
        if (state is RoleManagementActionSuccess) {
          Navigator.of(context).pop();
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
      child: BlocBuilder<RoleManagementBloc, RoleManagementState>(
        builder: (context, state) {
          final bool isSaving = state is RoleManagementLoading;

          return AlertDialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: isMobileSmall ? 12 : 18,
              vertical: isMobileSmall ? 14 : 24,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(sizes.radius),
            ),
            titlePadding: EdgeInsets.fromLTRB(
              isMobileSmall ? 14 : 18,
              16,
              isMobileSmall ? 14 : 18,
              10,
            ),
            contentPadding: EdgeInsets.fromLTRB(
              isMobileSmall ? 12 : 16,
              10,
              isMobileSmall ? 12 : 16,
              6,
            ),
            actionsPadding: EdgeInsets.fromLTRB(
              isMobileSmall ? 14 : 18,
              8,
              isMobileSmall ? 14 : 18,
              14,
            ),
            title: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxDialogWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: isMobileSmall ? 16 : 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(
                        context,
                      ).textTheme.bodySmall?.color?.withOpacity(0.7),
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            content: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxDialogWidth),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _nameController,
                      enabled: !isSaving,
                      decoration: const InputDecoration(
                        labelText: "Nama Role",
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),

                    SizedBox(height: isMobileSmall ? 14 : 18),

                    Row(
                      children: [
                        Text(
                          "Permissions",
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const Spacer(),
                        if (_selectedPermissionIds.isNotEmpty)
                          Text(
                            "${_selectedPermissionIds.length} dipilih",
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.color
                                      ?.withOpacity(0.7),
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Divider(height: 1),

                    const SizedBox(height: 10),

                    ...groupEntries.map((entry) {
                      final groupName = entry.key;
                      final perms = entry.value;

                      return Padding(
                        padding: EdgeInsets.only(top: isMobileSmall ? 12 : 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              groupName,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.black.withOpacity(0.65),
                                  ),
                            ),
                            const SizedBox(height: 10),

                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: perms.map((permission) {
                                final isSelected = _selectedPermissionIds
                                    .contains(permission.id);

                                return FilterChip(
                                  selected: isSelected,
                                  onSelected: isSaving
                                      ? null
                                      : (selected) {
                                          setState(() {
                                            if (selected) {
                                              _selectedPermissionIds.add(
                                                permission.id,
                                              );
                                            } else {
                                              _selectedPermissionIds.remove(
                                                permission.id,
                                              );
                                            }
                                          });
                                        },
                                  labelPadding: EdgeInsets.symmetric(
                                    horizontal: isMobileSmall ? 8 : 10,
                                    vertical: isMobileSmall ? 6 : 7,
                                  ),
                                  label: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      // ✅ batasi agar chip tidak “melebar” bikin layout jelek di HP kecil
                                      maxWidth: isMobileSmall ? 220 : 260,
                                    ),
                                    child: Text(
                                      permission.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    }),

                    SizedBox(height: isMobileSmall ? 10 : 14),
                  ],
                ),
              ),
            ),
            actions: [
              if (isMobile) ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text("Batal"),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: isSaving ? null : () => _submit(context),
                    child: isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(widget.role == null ? "Simpan" : "Update"),
                  ),
                ),
              ] else ...[
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text("Batal"),
                ),
                FilledButton(
                  onPressed: isSaving ? null : () => _submit(context),
                  child: isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(widget.role == null ? "Simpan" : "Update"),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
