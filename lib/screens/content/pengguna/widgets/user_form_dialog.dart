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

import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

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

  // Lokasi (hanya untuk cashier)
  _LocationMode _locationMode = _LocationMode.all;
  final List<int> _selectedLocationIds = <int>[];

  List<dynamic> _cachedLocations = const [];

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  late final bool _isEditing;

  bool _loginUserIsSuperAdmin = false;
  bool _loginUserIsAdmin = false;

  // ------------------------------------------------------------
  // Helpers
  // ------------------------------------------------------------

  bool _isSuperAdminRole(String roleName) {
    final name = roleName.toLowerCase().trim();
    return name == 'super admin' ||
        name == 'superadmin' ||
        name == 'super-admin';
  }

  bool _isAdminRole(String roleName) {
    final name = roleName.toLowerCase().trim();
    return (name == 'admin' || name == 'administrator') &&
        !name.contains('super');
  }

  bool _isRoleAllowedForAdmin(String roleName) {
    final name = roleName.toLowerCase().trim();
    return name == 'kasir' ||
        name.contains('kasir') ||
        name == 'cashier' ||
        name.contains('cashier') ||
        name == 'customer' ||
        name.contains('customer') ||
        name == 'finance' ||
        name.contains('finance') ||
        name == 'gate_keeper' ||
        name.contains('gate_keeper') ||
        name.contains('gate keeper') || // ✅ tambah ini
        name.contains('gatekeepers') || // ✅ tambah ini
        _isSuperAdminRole(name);
  }

  dynamic _findRoleById(RoleManagementLoaded roleState, int? roleId) {
    if (roleId == null) return null;
    for (final r in roleState.roles) {
      if ((r as dynamic).id == roleId) return r;
    }
    return null;
  }

  /// Role yang butuh pilih lokasi: hanya cashier (gate_keeper tidak lagi memakai akses lokasi)
  bool _isRoleWithLocationByName(String? roleName) {
    final name = (roleName ?? '').toString().trim().toLowerCase();
    return name == 'kasir' ||
        name.contains('kasir') ||
        name == 'cashier' ||
        name.contains('cashier');
  }

  bool _isRoleWithLocation(RoleManagementLoaded roleState, int? roleId) {
    final role = _findRoleById(roleState, roleId);
    if (role == null) return false;
    return _isRoleWithLocationByName((role as dynamic).name?.toString());
  }

  /// Label singkat untuk role (untuk pesan UI) — saat ini hanya dipanggil untuk cashier
  String _roleLabel(RoleManagementLoaded roleState, int? roleId) {
    final role = _findRoleById(roleState, roleId);
    if (role == null) return 'role ini';
    return 'Kasir';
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

    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      final loginRoleName = authState.user.role.name;
      _loginUserIsSuperAdmin = _isSuperAdminRole(loginRoleName);
      _loginUserIsAdmin = _isAdminRole(loginRoleName);
    }

    final locationState = context.read<EventLocationBloc>().state;
    if (locationState is LocationLoaded) {
      _cachedLocations = locationState.locations;
    } else {
      context.read<EventLocationBloc>().add(FetchLocations());
    }

    if (_isEditing && widget.user != null) {
      final u = widget.user!;
      _nameController.text = u.name;
      _usernameController.text = u.username;
      _emailController.text = u.email.toString();
      _phoneController.text = u.phone.toString();
      _selectedRoleId = u.role.id;

      _selectedLocationIds.clear();
      final accessibleLocs = u.accessibleLocations;
      if (accessibleLocs != null && accessibleLocs.isNotEmpty) {
        _selectedLocationIds.addAll(accessibleLocs.map((e) => e.id));
        _locationMode = _LocationMode.specific;
      } else {
        _locationMode = _LocationMode.all;
      }
    } else {
      _locationMode = _LocationMode.all;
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

  void _submitForm({required bool isLocationRole}) {
    debugPrint('=== SUBMIT ===');
    debugPrint('locationMode: $_locationMode');
    debugPrint('selectedLocationIds: $_selectedLocationIds');
    debugPrint('cachedLocations count: ${_cachedLocations.length}');

    if (!_formKey.currentState!.validate()) return;

    if (!_isEditing && _passwordController.text.isEmpty) {
      _showFailure('Password wajib diisi untuk user baru');
      return;
    }

    if (_selectedRoleId == null) {
      _showFailure('Role wajib dipilih');
      return;
    }

    if (isLocationRole) {
      if (_locationMode == _LocationMode.specific &&
          _selectedLocationIds.isEmpty) {
        _showFailure(
          'Pilih minimal 1 lokasi, atau pilih "Semua Lokasi / Tanpa Lokasi".',
        );
        return;
      }
    }

    List<int>? locationIds;

    if (!isLocationRole) {
      locationIds = null;
    } else {
      switch (_locationMode) {
        case _LocationMode.none:
          locationIds = null;
          break;
        case _LocationMode.all:
          final allIds = _cachedLocations
              .map((l) => (l as dynamic).id as int)
              .toList(growable: false);
          locationIds = allIds.isNotEmpty ? allIds : null;
          break;
        case _LocationMode.specific:
          locationIds = List<int>.from(_selectedLocationIds);
          break;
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
                  if (_loginUserIsAdmin && !_loginUserIsSuperAdmin) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 14,
                            color: Colors.orange.shade700,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Sebagai Admin, Anda dapat membuat user dengan role Kasir, Gate Keeper, Customer, Finance, atau SuperAdmin.',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.orange.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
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
                          onInvoke: (intent) => null,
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
                                        : () => setState(
                                            () => _obscurePassword =
                                                !_obscurePassword,
                                          ),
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
                                            : () => setState(
                                                () => _obscureConfirmPassword =
                                                    !_obscureConfirmPassword,
                                              ),
                                      ),
                                    ),
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Wajib diisi';
                                  }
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

                                final filteredRoles = roleState.roles.where((
                                  role,
                                ) {
                                  final roleName =
                                      (role as dynamic).name?.toString() ?? '';
                                  if (_loginUserIsSuperAdmin) return true;
                                  if (_loginUserIsAdmin) {
                                    return _isRoleAllowedForAdmin(roleName);
                                  }
                                  return true;
                                }).toList();

                                final selectedRoleInFiltered = filteredRoles
                                    .any(
                                      (r) =>
                                          (r as dynamic).id == _selectedRoleId,
                                    );
                                if (!selectedRoleInFiltered &&
                                    _selectedRoleId != null) {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted) {
                                      setState(() => _selectedRoleId = null);
                                    }
                                  });
                                }

                                // ✅ Pakai helper baru (hanya cashier)
                                final isLocationRole = _isRoleWithLocation(
                                  roleState,
                                  _selectedRoleId,
                                );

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
                                                  isLocationRole:
                                                      isLocationRole,
                                                );
                                              }
                                              return null;
                                            },
                                          ),
                                    },
                                    child: Column(
                                      children: [
                                        // ── ROLE DROPDOWN ──────────────
                                        DropdownButtonFormField<int>(
                                          value: _selectedRoleId,
                                          isExpanded: true,
                                          decoration: _dec('Role'),
                                          items: filteredRoles.map((role) {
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
                                                    // Reset lokasi jika role ganti ke non-location role
                                                    final nowLocationRole =
                                                        _isRoleWithLocation(
                                                          roleState,
                                                          value,
                                                        );
                                                    if (!nowLocationRole) {
                                                      _selectedLocationIds
                                                          .clear();
                                                      _locationMode =
                                                          _LocationMode.all;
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

                                        // ── LOKASI — hanya cashier
                                        if (isLocationRole)
                                          BlocBuilder<
                                            EventLocationBloc,
                                            EventLocationState
                                          >(
                                            builder: (context, locationState) {
                                              if (locationState
                                                  is LocationLoaded) {
                                                _cachedLocations =
                                                    locationState.locations;
                                              }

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
                                              final roleLabel = _roleLabel(
                                                roleState,
                                                _selectedRoleId,
                                              );

                                              return Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  // Info label role
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          bottom: 8,
                                                        ),
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          Icons.place_outlined,
                                                          size: 14,
                                                          color: Theme.of(
                                                            context,
                                                          ).colorScheme.primary,
                                                        ),
                                                        const SizedBox(
                                                          width: 4,
                                                        ),
                                                        Text(
                                                          'Akses Lokasi ($roleLabel)',
                                                          style: Theme.of(context)
                                                              .textTheme
                                                              .bodySmall
                                                              ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),

                                                  DropdownButtonFormField<
                                                    _LocationMode
                                                  >(
                                                    value: _locationMode,
                                                    isExpanded: true,
                                                    decoration: _dec(
                                                      'Mode Lokasi',
                                                      hint: 'Atur akses lokasi',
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
                                                            key: ValueKey(id),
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
                                                                    debugPrint(
                                                                      'Chip tapped: id=$id, name=$name, val=$val',
                                                                    );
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
                  final bool isLocationRole = roleState is RoleManagementLoaded
                      ? _isRoleWithLocation(roleState, _selectedRoleId)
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
                              : () =>
                                    _submitForm(isLocationRole: isLocationRole),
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
                            : () => _submitForm(isLocationRole: isLocationRole),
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
