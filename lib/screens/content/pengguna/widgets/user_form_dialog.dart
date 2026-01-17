import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';

import 'package:funderland_indonesia/bloc/user_management/user_management_bloc.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_event.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_state.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';
import 'package:funderland_indonesia/models/login_response.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

class UserFormDialog extends StatefulWidget {
  final User? user;

  const UserFormDialog({super.key, this.user});

  @override
  State<UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<UserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  int? _selectedRoleId;
  String? _selectedShift; // 'pagi' | 'siang' | 'malam'
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _isEditing = widget.user != null;

    if (_isEditing && widget.user != null) {
      _nameController.text = widget.user!.name;
      _usernameController.text = widget.user!.username;
      _emailController.text = widget.user!.email;
      _phoneController.text = widget.user!.phone;
      _selectedRoleId = widget.user!.role.id;
      _selectedShift = widget.user!.shift;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (!_formKey.currentState!.validate()) return;

    if (!_isEditing && _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password wajib diisi untuk user baru')),
      );
      return;
    }

    if (_selectedRoleId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Role wajib dipilih')));
      return;
    }

    if (_isEditing) {
      context.read<UserManagementBloc>().add(
        UpdateUserRequested(
          userId: widget.user!.id,
          name: _nameController.text.trim(),
          username: _usernameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _phoneController.text.trim(),
          roleId: _selectedRoleId,
          shift: _selectedShift,
        ),
      );
    } else {
      context.read<UserManagementBloc>().add(
        CreateUserRequested(
          name: _nameController.text.trim(),
          username: _usernameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _phoneController.text.trim(),
          password: _passwordController.text,
          roleId: _selectedRoleId!,
          shift: _selectedShift,
        ),
      );
    }
  }

  bool _isKasir(RoleManagementLoaded roleState) {
    if (_selectedRoleId == null) return false;
    return roleState.roles.any(
      (r) =>
          r.id == _selectedRoleId &&
          r.name.toString().toLowerCase().trim() == 'kasir',
    );
  }

  InputDecoration _dec(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(),
      isDense: true,
    );
  }

  Widget _eyeButton({required bool value, required VoidCallback onTap}) {
    return IconButton(
      onPressed: onTap,
      icon: Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: Icon(value ? Icons.visibility_off : Icons.visibility),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    // ✅ width dialog adaptif
    final double maxDialogWidth = isDesktop ? 560 : 620;
    final EdgeInsets contentPad = EdgeInsets.fromLTRB(
      isMobileSmall ? 12 : 16,
      10,
      isMobileSmall ? 12 : 16,
      6,
    );

    final titleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w800,
      fontSize: isMobileSmall ? 16 : 18,
    );

    final subtitleStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
      height: 1.2,
    );

    return BlocListener<UserManagementBloc, UserManagementState>(
      listener: (context, state) {
        if (state is UserManagementActionSuccess) {
          Navigator.of(context).pop();
        } else if (state is UserManagementFailure) {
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
        }
      },
      child: BlocBuilder<UserManagementBloc, UserManagementState>(
        builder: (context, state) {
          final isLoading = state is UserManagementLoading;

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
            contentPadding: contentPad,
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
                    _isEditing ? 'Edit User' : 'Tambah User Baru',
                    style: titleStyle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isEditing
                        ? 'Perbarui data user dan role yang sesuai.'
                        : 'Isi data user baru. Password wajib untuk user baru.',
                    style: subtitleStyle,
                  ),
                ],
              ),
            ),
            content: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxDialogWidth),
              child: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: _nameController,
                        decoration: _dec('Nama Lengkap'),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                        enabled: !isLoading,
                        textInputAction: TextInputAction.next,
                      ),
                      SizedBox(height: isMobileSmall ? 12 : 16),

                      TextFormField(
                        controller: _usernameController,
                        decoration: _dec('Username'),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                        enabled: !isLoading,
                        textInputAction: TextInputAction.next,
                      ),
                      SizedBox(height: isMobileSmall ? 12 : 16),

                      TextFormField(
                        controller: _emailController,
                        decoration: _dec('Email'),
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                        enabled: !isLoading,
                        textInputAction: TextInputAction.next,
                      ),
                      SizedBox(height: isMobileSmall ? 12 : 16),

                      TextFormField(
                        controller: _phoneController,
                        decoration: _dec('Nomor Telepon'),
                        keyboardType: TextInputType.phone,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                        enabled: !isLoading,
                        textInputAction: _isEditing
                            ? TextInputAction.done
                            : TextInputAction.next,
                      ),

                      if (!_isEditing) ...[
                        SizedBox(height: isMobileSmall ? 12 : 16),

                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: _dec('Password').copyWith(
                            suffixIcon: _eyeButton(
                              value: _obscurePassword,
                              onTap: isLoading
                                  ? () {}
                                  : () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                            ),
                          ),
                          validator: (v) =>
                              (v == null || v.isEmpty) ? 'Wajib diisi' : null,
                          enabled: !isLoading,
                          textInputAction: TextInputAction.next,
                        ),
                        SizedBox(height: isMobileSmall ? 12 : 16),

                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscureConfirmPassword,
                          decoration: _dec('Konfirmasi Password').copyWith(
                            suffixIcon: _eyeButton(
                              value: _obscureConfirmPassword,
                              onTap: isLoading
                                  ? () {}
                                  : () => setState(
                                      () => _obscureConfirmPassword =
                                          !_obscureConfirmPassword,
                                    ),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Wajib diisi';
                            if (v != _passwordController.text)
                              return 'Password tidak cocok';
                            return null;
                          },
                          enabled: !isLoading,
                          textInputAction: TextInputAction.done,
                        ),
                      ],

                      SizedBox(height: isMobileSmall ? 12 : 16),

                      BlocBuilder<RoleManagementBloc, RoleManagementState>(
                        builder: (context, roleState) {
                          if (roleState is RoleManagementLoaded) {
                            return DropdownButtonFormField<int>(
                              value: _selectedRoleId,
                              isExpanded: true, // ✅ anti overflow
                              decoration: _dec('Role'),
                              items: roleState.roles.map((role) {
                                return DropdownMenuItem<int>(
                                  value: role.id,
                                  child: Text(
                                    role.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: isLoading
                                  ? null
                                  : (value) {
                                      setState(() => _selectedRoleId = value);

                                      // reset shift kalau berubah dari kasir
                                      final nowKasir =
                                          value != null &&
                                          roleState.roles.any(
                                            (r) =>
                                                r.id == value &&
                                                r.name.toLowerCase().trim() ==
                                                    'kasir',
                                          );
                                      if (!nowKasir && _selectedShift != null) {
                                        setState(() => _selectedShift = null);
                                      }
                                    },
                              validator: (v) =>
                                  v == null ? 'Role wajib dipilih' : null,
                            );
                          }

                          return const SizedBox(
                            height: 52,
                            child: Center(child: CircularProgressIndicator()),
                          );
                        },
                      ),

                      BlocBuilder<RoleManagementBloc, RoleManagementState>(
                        builder: (context, roleState) {
                          if (roleState is RoleManagementLoaded) {
                            final kasir = _isKasir(roleState);
                            if (!kasir) return const SizedBox.shrink();

                            return Column(
                              children: [
                                SizedBox(height: isMobileSmall ? 12 : 16),
                                DropdownButtonFormField<String>(
                                  value: _selectedShift,
                                  isExpanded: true, // ✅ anti overflow
                                  decoration: _dec(
                                    'Shift Kerja',
                                    hint: 'Pilih shift kerja',
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'pagi',
                                      child: Text('Pagi'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'siang',
                                      child: Text('Siang'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'malam',
                                      child: Text('Malam'),
                                    ),
                                  ],
                                  onChanged: isLoading
                                      ? null
                                      : (value) => setState(
                                          () => _selectedShift = value,
                                        ),
                                  validator: (v) => v == null
                                      ? 'Shift wajib dipilih untuk kasir'
                                      : null,
                                ),
                              ],
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              if (isMobile) ...[
                // ✅ mobile: tombol full width biar gampang tap
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: isLoading
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: isLoading ? null : _submitForm,
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(_isEditing ? 'Update' : 'Tambah'),
                  ),
                ),
              ] else ...[
                TextButton(
                  onPressed: isLoading
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: isLoading ? null : _submitForm,
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isEditing ? 'Update' : 'Tambah'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
