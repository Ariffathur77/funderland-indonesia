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
  String? _selectedShift; // Shift kerja untuk kasir ('pagi', 'siang', 'malam')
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
      _selectedShift = widget.user!.shift; // Load existing shift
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

  @override
  Widget build(BuildContext context) {
    return BlocListener<UserManagementBloc, UserManagementState>(
      listener: (context, state) {
        if (state is UserManagementActionSuccess) {
          Navigator.of(context).pop(); // Close dialog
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
            title: Text(_isEditing ? 'Edit User' : 'Tambah User Baru'),
            content: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nama Lengkap',
                      ),
                      validator: (v) =>
                          v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      enabled: !isLoading,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _usernameController,
                      decoration: const InputDecoration(labelText: 'Username'),
                      validator: (v) =>
                          v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      enabled: !isLoading,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _emailController,
                      decoration: const InputDecoration(labelText: 'Email'),
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) =>
                          v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      enabled: !isLoading,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneController,
                      decoration: const InputDecoration(
                        labelText: 'Nomor Telepon',
                      ),
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                          v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      enabled: !isLoading,
                    ),
                    if (!_isEditing) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            icon: Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                            onPressed: isLoading
                                ? null
                                : () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                          ),
                        ),
                        validator: (v) =>
                            v?.isEmpty ?? true ? 'Wajib diisi' : null,
                        enabled: !isLoading,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: _obscureConfirmPassword,
                        decoration: InputDecoration(
                          labelText: 'Konfirmasi Password',
                          suffixIcon: IconButton(
                            icon: Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                            onPressed: isLoading
                                ? null
                                : () => setState(
                                    () => _obscureConfirmPassword =
                                        !_obscureConfirmPassword,
                                  ),
                          ),
                        ),
                        validator: (v) {
                          if (v != _passwordController.text) {
                            return 'Password tidak cocok';
                          }
                          return null;
                        },
                        enabled: !isLoading,
                      ),
                    ],
                    const SizedBox(height: 16),
                    BlocBuilder<RoleManagementBloc, RoleManagementState>(
                      builder: (context, roleState) {
                        if (roleState is RoleManagementLoaded) {
                          return DropdownButtonFormField<int>(
                            initialValue: _selectedRoleId,
                            decoration: const InputDecoration(
                              labelText: 'Role',
                            ),
                            items: roleState.roles.map((role) {
                              return DropdownMenuItem(
                                value: role.id,
                                child: Text(role.name),
                              );
                            }).toList(),
                            onChanged: isLoading
                                ? null
                                : (value) {
                                    setState(() => _selectedRoleId = value);
                                    // Reset shift jika role berubah dari kasir
                                    if (_selectedShift != null &&
                                        value != null &&
                                        !roleState.roles.any(
                                          (role) =>
                                              role.id == value &&
                                              role.name.toLowerCase() ==
                                                  'kasir',
                                        )) {
                                      setState(() => _selectedShift = null);
                                    }
                                  },
                            validator: (v) =>
                                v == null ? 'Role wajib dipilih' : null,
                          );
                        }
                        return const SizedBox(
                          height: 50,
                          child: Center(child: CircularProgressIndicator()),
                        );
                      },
                    ),
                    // Shift field - hanya tampil untuk role kasir
                    BlocBuilder<RoleManagementBloc, RoleManagementState>(
                      builder: (context, roleState) {
                        if (roleState is RoleManagementLoaded) {
                          final isKasir =
                              _selectedRoleId != null &&
                              roleState.roles.any(
                                (role) =>
                                    role.id == _selectedRoleId &&
                                    role.name.toLowerCase() == 'kasir',
                              );

                          if (isKasir) {
                            return Column(
                              children: [
                                const SizedBox(height: 16),
                                DropdownButtonFormField<String>(
                                  initialValue: _selectedShift,
                                  decoration: const InputDecoration(
                                    labelText: 'Shift Kerja',
                                    hintText: 'Pilih shift kerja',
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
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isLoading ? null : () => Navigator.of(context).pop(),
                child: const Text('Batal'),
              ),
              ElevatedButton(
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
          );
        },
      ),
    );
  }
}
