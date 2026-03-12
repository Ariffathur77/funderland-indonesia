import 'dart:ui';

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';
import 'package:funderland_indonesia/models/role_models.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';

class RoleFormDialog extends StatefulWidget {
  final Role? role;
  final List<Permission> allPermissions;

  /// ✅ WAJIB: non-null
  final RoleManagementBloc roleBloc;

  const RoleFormDialog({
    super.key,
    this.role,
    required this.allPermissions,
    required this.roleBloc,
  });

  @override
  State<RoleFormDialog> createState() => _RoleFormDialogState();
}

class _RoleFormDialogState extends State<RoleFormDialog> {
  late final TextEditingController _nameController;
  late final Set<int> _selectedPermissionIds;

  final FocusNode _dialogFocusNode = FocusNode(debugLabel: 'role_dialog_focus');

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.role?.name ?? "");
    _selectedPermissionIds =
        widget.role?.permissions.map((p) => p.id).toSet() ?? <int>{};

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _dialogFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dialogFocusNode.dispose();
    super.dispose();
  }

  void _snackFail(String msg) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final snackBar = SnackBar(
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        content: AwesomeSnackbarContent(
          title: 'Gagal!',
          message: msg,
          contentType: ContentType.failure,
        ),
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(snackBar);
    });
  }

  bool _isEnter(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter;

  void _submit({required bool isSaving}) {
    if (isSaving) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _snackFail("Nama role wajib diisi");
      return;
    }

    final permIds = _selectedPermissionIds.toList();

    if (widget.role == null) {
      widget.roleBloc.add(
        CreateRoleRequested(name: name, permissionIds: permIds),
      );
    } else {
      widget.roleBloc.add(
        UpdateRoleRequested(
          roleId: widget.role!.id,
          name: name,
          permissionIds: permIds,
        ),
      );
    }
  }

  KeyEventResult _handleKey(KeyEvent event, bool isSaving) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final shiftPressed =
        pressed.contains(LogicalKeyboardKey.shiftLeft) ||
        pressed.contains(LogicalKeyboardKey.shiftRight);

    // Shift+Enter => abaikan
    if (shiftPressed) return KeyEventResult.ignored;

    if (_isEnter(event.logicalKey)) {
      _submit(isSaving: isSaving);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    // ✅ grouping permission
    final Map<String, List<Permission>> grouped = {};
    for (final p in widget.allPermissions) {
      final g = (p.group).toString().trim().isEmpty ? 'Lainnya' : p.group;
      (grouped[g] ??= <Permission>[]).add(p);
    }

    final groups = grouped.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    for (final e in groups) {
      e.value.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    }

    final title = widget.role == null ? "Tambah Role Baru" : "Edit Role";
    final subtitle = widget.role == null
        ? "Buat role dan pilih permission yang dibutuhkan."
        : "Perbarui nama role dan permission.";

    final double maxDialogWidth = isDesktop ? 680 : 740;

    return BlocConsumer<RoleManagementBloc, RoleManagementState>(
      // ✅ PAKAI BLOC YANG DIKIRIM (bukan context)
      bloc: widget.roleBloc,
      listener: (context, state) {
        if (state is RoleManagementActionSuccess) {
          Navigator.of(context).pop();
        } else if (state is RoleManagementFailure) {
          _snackFail(state.error);
        }
      },
      builder: (context, state) {
        final isSaving = state is RoleManagementLoading;

        return Focus(
          focusNode: _dialogFocusNode,
          autofocus: true,
          onKeyEvent: (_, event) => _handleKey(event, isSaving),
          child: AlertDialog(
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
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(isSaving: isSaving),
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
                    ...groups.map((entry) {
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
                                final selected = _selectedPermissionIds
                                    .contains(permission.id);

                                return FilterChip(
                                  selected: selected,
                                  onSelected: isSaving
                                      ? null
                                      : (v) {
                                          setState(() {
                                            if (v) {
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
                    }).toList(),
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
                    onPressed: isSaving
                        ? null
                        : () => _submit(isSaving: isSaving),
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
                  onPressed: isSaving
                      ? null
                      : () => _submit(isSaving: isSaving),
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
          ),
        );
      },
    );
  }
}
