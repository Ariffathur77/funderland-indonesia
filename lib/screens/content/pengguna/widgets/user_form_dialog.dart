// lib/screens/content/user_management/widgets/user_form_dialog.dart
// FULL CODE — UserFormDialog (Enter = Submit / Simpan)
// FIX:
// - Lokasi hanya untuk role kasir/cashier
// - Role non-kasir (superadmin/admin/dll) => locationIds selalu null (full access by role)
// - UI lokasi disembunyikan/dikunci untuk non-kasir
// - ENTER / NUMPAD ENTER tetap submit
// - Support ActionLoading/ActionFailure dari bloc baru

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:shimmer/shimmer.dart';

import 'package:funderland_indonesia/bloc/user_management/user_management_bloc.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_event.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_state.dart';

import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';

import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/models/login_response.dart';

import 'package:funderland_indonesia/widgets/app_responsive.dart';

class UserFormDialog extends StatefulWidget {
  final User? user;

  const UserFormDialog({super.key, this.user});

  @override
  State<UserFormDialog> createState() => _UserFormDialogState();
}

class _SubmitIntent extends Intent {
  const _SubmitIntent();
}

enum _LocationMode { all, specific, none }

class _UserFormDialogState extends State<UserFormDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  int? _selectedRoleId;

  // Lokasi (untuk kasir saja)
  _LocationMode _locationMode = _LocationMode.all;
  final List<int> _selectedLocationIds = <int>[];
  List<dynamic> _cachedLocations = const [];

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  late final bool _isEditing;

  // ------------------------------------------------------------
  // Helpers
  // ------------------------------------------------------------

  dynamic _findRoleById(RoleManagementLoaded roleState, int? roleId) {
    if (roleId == null) return null;
    for (final r in roleState.roles) {
      final rid = (r as dynamic).id;
      if (rid == roleId) return r;
    }
    return null;
  }

  bool _isKasirByRoleName(String? roleName) {
    final name = (roleName ?? '').toString().trim().toLowerCase();
    return name == 'kasir' ||
        name == 'cashier' ||
        name.contains('kasir') ||
        name.contains('cashier');
  }

  bool _isKasir(RoleManagementLoaded roleState, int? roleId) {
    final role = _findRoleById(roleState, roleId);
    if (role == null) return false;
    final roleName = (role as dynamic).name?.toString();
    return _isKasirByRoleName(roleName);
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

  void _showFailure(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        content: AwesomeSnackbarContent(
          title: 'Gagal!',
          message: msg,
          contentType: ContentType.failure,
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // Lifecycle
  // ------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _isEditing = widget.user != null;

    context.read<EventLocationBloc>().add(FetchLocations());

    if (_isEditing && widget.user != null) {
      final u = widget.user!;

      _nameController.text = u.name;
      _usernameController.text = u.username;

      _emailController.text = (u.email ?? '').toString();
      _phoneController.text = (u.phone ?? '').toString();

      _selectedRoleId = u.role.id;

      // preload lokasi user (kalau user punya lokasi)
      _selectedLocationIds.clear();
      final accessibleLocs = u.accessibleLocations;
      if (accessibleLocs != null && accessibleLocs.isNotEmpty) {
        _selectedLocationIds.addAll(accessibleLocs.map((e) => e.id));
        _locationMode = _LocationMode.specific;
      } else if (u.locationId != null) {
        _selectedLocationIds.add(u.locationId!);
        _locationMode = _LocationMode.specific;
      } else {
        _locationMode = _LocationMode.none;
      }
    } else {
      _locationMode = _LocationMode.all; // create default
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

  // ------------------------------------------------------------
  // Submit
  // ------------------------------------------------------------

  void _submitForm({required bool isKasirRole}) {
    if (!_formKey.currentState!.validate()) return;

    if (!_isEditing && _passwordController.text.isEmpty) {
      _showFailure('Password wajib diisi untuk user baru');
      return;
    }

    if (_selectedRoleId == null) {
      _showFailure('Role wajib dipilih');
      return;
    }

    // ✅ kalau role kasir: validasi lokasi
    if (isKasirRole) {
      if (_locationMode == _LocationMode.specific &&
          _selectedLocationIds.isEmpty) {
        _showFailure(
          'Pilih minimal 1 lokasi, atau pilih "Semua Lokasi / Tanpa Lokasi".',
        );
        return;
      }
    }

    // ✅ build locationIds payload
    // IMPORTANT: backend kamu hanya menerima locationIds untuk kasir.
    // Non-kasir => selalu null (akses full by role)
    List<int>? locationIds;
    if (!isKasirRole) {
      locationIds = null;
    } else {
      if (_locationMode == _LocationMode.none) {
        locationIds = null;
      } else if (_locationMode == _LocationMode.all) {
        final allIds = _cachedLocations
            .map((l) => (l as dynamic).id as int)
            .toList(growable: false);
        locationIds = allIds.isNotEmpty ? allIds : null;
      } else {
        locationIds = List<int>.from(_selectedLocationIds);
      }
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
          locationIds: locationIds,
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
          locationIds: locationIds,
        ),
      );
    }
  }

  bool _isLoadingState(UserManagementState s) =>
      s is UserManagementActionLoading;

  // ------------------------------------------------------------
  // UI
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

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
        } else if (state is UserManagementActionFailure) {
          _showFailure(state.error);
        } else if (state is UserManagementFailure) {
          _showFailure(state.error);
        }
      },
      child: BlocBuilder<UserManagementBloc, UserManagementState>(
        builder: (context, state) {
          final isLoading = _isLoadingState(state);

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
                child: Focus(
                  autofocus: true,
                  child: Shortcuts(
                    shortcuts: <ShortcutActivator, Intent>{
                      const SingleActivator(LogicalKeyboardKey.enter):
                          const _SubmitIntent(),
                      const SingleActivator(LogicalKeyboardKey.numpadEnter):
                          const _SubmitIntent(),
                    },
                    child: Actions(
                      actions: <Type, Action<Intent>>{
                        _SubmitIntent: CallbackAction<_SubmitIntent>(
                          onInvoke: (intent) {
                            // roleState belum tentu loaded di sini, submit via tombol akan aman.
                            // Enter submit: kita akan hitung role kasir di bawah via RoleManagementBloc.
                            return null;
                          },
                        ),
                      },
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
                                        : () => setState(() {
                                            _obscurePassword =
                                                !_obscurePassword;
                                          }),
                                  ),
                                ),
                                validator: (v) => (v == null || v.isEmpty)
                                    ? 'Wajib diisi'
                                    : null,
                                enabled: !isLoading,
                                textInputAction: TextInputAction.next,
                              ),
                              SizedBox(height: isMobileSmall ? 12 : 16),
                              TextFormField(
                                controller: _confirmPasswordController,
                                obscureText: _obscureConfirmPassword,
                                decoration: _dec('Konfirmasi Password')
                                    .copyWith(
                                      suffixIcon: _eyeButton(
                                        value: _obscureConfirmPassword,
                                        onTap: isLoading
                                            ? () {}
                                            : () => setState(() {
                                                _obscureConfirmPassword =
                                                    !_obscureConfirmPassword;
                                              }),
                                      ),
                                    ),
                                validator: (v) {
                                  if (v == null || v.isEmpty)
                                    return 'Wajib diisi';
                                  if (v != _passwordController.text) {
                                    return 'Password tidak cocok';
                                  }
                                  return null;
                                },
                                enabled: !isLoading,
                                textInputAction: TextInputAction.done,
                              ),
                            ],

                            SizedBox(height: isMobileSmall ? 12 : 16),

                            // ROLE + LOCATION depends on role state
                            BlocBuilder<
                              RoleManagementBloc,
                              RoleManagementState
                            >(
                              builder: (context, roleState) {
                                if (roleState is! RoleManagementLoaded) {
                                  return const SizedBox(
                                    height: 52,
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }

                                final isKasirRole = _isKasir(
                                  roleState,
                                  _selectedRoleId,
                                );

                                // ENTER submit: sekarang bisa karena roleState sudah loaded
                                // (kita wrap shortcuts/actions di bawah role builder biar punya isKasirRole)
                                return Shortcuts(
                                  shortcuts: <ShortcutActivator, Intent>{
                                    const SingleActivator(
                                      LogicalKeyboardKey.enter,
                                    ): const _SubmitIntent(),
                                    const SingleActivator(
                                      LogicalKeyboardKey.numpadEnter,
                                    ): const _SubmitIntent(),
                                  },
                                  child: Actions(
                                    actions: <Type, Action<Intent>>{
                                      _SubmitIntent:
                                          CallbackAction<_SubmitIntent>(
                                            onInvoke: (intent) {
                                              if (!isLoading) {
                                                _submitForm(
                                                  isKasirRole: isKasirRole,
                                                );
                                              }
                                              return null;
                                            },
                                          ),
                                    },
                                    child: Column(
                                      children: [
                                        DropdownButtonFormField<int>(
                                          value: _selectedRoleId,
                                          isExpanded: true,
                                          decoration: _dec('Role'),
                                          items: roleState.roles.map((role) {
                                            final r = role as dynamic;
                                            return DropdownMenuItem<int>(
                                              value: r.id as int,
                                              child: Text(
                                                (r.name ?? '').toString(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            );
                                          }).toList(),
                                          onChanged: isLoading
                                              ? null
                                              : (value) {
                                                  if (value == null) return;
                                                  setState(() {
                                                    _selectedRoleId = value;

                                                    final nowKasir = _isKasir(
                                                      roleState,
                                                      value,
                                                    );

                                                    // ✅ kalau non-kasir, bersihkan lokasi agar tidak terkirim
                                                    if (!nowKasir) {
                                                      _selectedLocationIds
                                                          .clear();
                                                      _locationMode = _LocationMode
                                                          .all; // bebas, tapi tidak akan dikirim
                                                    } else {
                                                      // kasir: defaultkan ke specific biar user pilih (optional)
                                                      if (_locationMode !=
                                                          _LocationMode
                                                              .specific) {
                                                        _locationMode =
                                                            _LocationMode
                                                                .specific;
                                                        _selectedLocationIds
                                                            .clear();
                                                      }
                                                    }
                                                  });
                                                },
                                          validator: (v) => v == null
                                              ? 'Role wajib dipilih'
                                              : null,
                                        ),

                                        SizedBox(
                                          height: isMobileSmall ? 12 : 16,
                                        ),

                                        // ✅ LOCATION hanya muncul untuk kasir
                                        if (isKasirRole)
                                          BlocBuilder<
                                            EventLocationBloc,
                                            EventLocationState
                                          >(
                                            builder: (context, locationState) {
                                              if (locationState
                                                  is! LocationLoaded) {
                                                return SizedBox(
                                                  height: 52,
                                                  child: Row(
                                                    children: const [
                                                      Expanded(
                                                        child: Text(
                                                          'Memuat lokasi...',
                                                        ),
                                                      ),
                                                      SizedBox(width: 8),
                                                      SizedBox(
                                                        width: 20,
                                                        height: 20,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              }

                                              final locations =
                                                  locationState.locations;
                                              _cachedLocations = locations;

                                              return Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  DropdownButtonFormField<
                                                    _LocationMode
                                                  >(
                                                    value: _locationMode,
                                                    isExpanded: true,
                                                    decoration: _dec(
                                                      'Lokasi',
                                                      hint:
                                                          'Atur akses lokasi kasir',
                                                    ),
                                                    items: const [
                                                      DropdownMenuItem(
                                                        value:
                                                            _LocationMode.all,
                                                        child: Text(
                                                          'Semua Lokasi',
                                                        ),
                                                      ),
                                                      DropdownMenuItem(
                                                        value: _LocationMode
                                                            .specific,
                                                        child: Text(
                                                          'Pilih Beberapa Lokasi',
                                                        ),
                                                      ),
                                                      DropdownMenuItem(
                                                        value:
                                                            _LocationMode.none,
                                                        child: Text(
                                                          'Tanpa Lokasi',
                                                        ),
                                                      ),
                                                    ],
                                                    onChanged: isLoading
                                                        ? null
                                                        : (v) {
                                                            if (v == null)
                                                              return;
                                                            setState(() {
                                                              _locationMode = v;
                                                              if (_locationMode !=
                                                                  _LocationMode
                                                                      .specific) {
                                                                _selectedLocationIds
                                                                    .clear();
                                                              }
                                                            });
                                                          },
                                                  ),
                                                  if (_locationMode ==
                                                      _LocationMode
                                                          .specific) ...[
                                                    const SizedBox(height: 10),
                                                    Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Wrap(
                                                        spacing: 8,
                                                        runSpacing: 8,
                                                        children: locations.map((
                                                          loc,
                                                        ) {
                                                          final id =
                                                              (loc as dynamic)
                                                                      .id
                                                                  as int;
                                                          final name =
                                                              (loc as dynamic)
                                                                  .name
                                                                  ?.toString() ??
                                                              '';
                                                          final selected =
                                                              _selectedLocationIds
                                                                  .contains(id);

                                                          return FilterChip(
                                                            label: Text(
                                                              name,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                            ),
                                                            selected: selected,
                                                            onSelected:
                                                                isLoading
                                                                ? null
                                                                : (val) {
                                                                    setState(() {
                                                                      if (val) {
                                                                        _selectedLocationIds
                                                                            .add(
                                                                              id,
                                                                            );
                                                                      } else {
                                                                        _selectedLocationIds
                                                                            .remove(
                                                                              id,
                                                                            );
                                                                      }
                                                                    });
                                                                  },
                                                          );
                                                        }).toList(),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      _selectedLocationIds
                                                              .isEmpty
                                                          ? 'Belum ada lokasi dipilih.'
                                                          : '${_selectedLocationIds.length} lokasi dipilih.',
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall
                                                          ?.copyWith(
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .textTheme
                                                                    .bodySmall
                                                                    ?.color
                                                                    ?.withOpacity(
                                                                      0.7,
                                                                    ),
                                                          ),
                                                    ),
                                                  ],
                                                ],
                                              );
                                            },
                                          )
                                        else
                                          // ✅ Non-kasir: tampilkan info saja (tidak ada lokasi yang dikirim)
                                          Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: Theme.of(
                                                  context,
                                                ).dividerColor.withOpacity(0.7),
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.verified_user,
                                                  size: 18,
                                                  color: Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    'Akses lokasi: Semua lokasi (otomatis berdasarkan role)',
                                                    style: Theme.of(
                                                      context,
                                                    ).textTheme.bodySmall,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              Builder(
                builder: (context) {
                  final roleState = context.watch<RoleManagementBloc>().state;
                  final bool isKasirRole = roleState is RoleManagementLoaded
                      ? _isKasir(roleState, _selectedRoleId)
                      : false;

                  if (isMobile) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton(
                          onPressed: isLoading
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text('Batal'),
                        ),
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: isLoading
                              ? null
                              : () => _submitForm(isKasirRole: isKasirRole),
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
                  }

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: isLoading
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: isLoading
                            ? null
                            : () => _submitForm(isKasirRole: isKasirRole),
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
            ],
          );
        },
      ),
    );
  }
}
