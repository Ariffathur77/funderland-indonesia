import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';

import 'package:funderland_indonesia/bloc/user_management/user_management_bloc.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_event.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_state.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'widgets/user_form_dialog.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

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
    context.read<EventLocationBloc>().add(FetchLocations());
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
      barrierDismissible: false,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Konfirmasi Hapus'),
        content: Text('Hapus user "${user.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              context.read<UserManagementBloc>().add(
                DeleteUserRequested(userId: user.id),
              );
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  void _showAwesomeSnack({
    required String title,
    required String message,
    required ContentType type,
  }) {
    final snackBar = SnackBar(
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      content: AwesomeSnackbarContent(
        title: title,
        message: message,
        contentType: type,
      ),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  List<User> _applySearch(List<User> users) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return users;

    return users.where((user) {
      final name = user.name.toLowerCase();
      final username = user.username.toLowerCase();
      final email = user.email?.toLowerCase() ?? "";
      final role = user.role.name.toLowerCase();

      return name.contains(q) ||
          username.contains(q) ||
          email.contains(q) ||
          role.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final sizes = AppSizes.of(context);

    final isDesktop = ResponsiveHelper.isDesktop(context);
    final isTablet = ResponsiveHelper.isTablet(context);
    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);

    // ✅ FULL WIDTH: padding tipis (hapus feel “kotak ditengah”)
    final double hPad = isDesktop ? 18 : (isTablet ? 16 : 14);
    final double topPad = isDesktop ? 16 : 12;
    final double bottomSafe = isMobile ? 110 : 22;

    final titleStyle = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      fontSize: isDesktop ? 22 : (isMobileSmall ? 18 : 20),
    );

    final subStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
      fontSize: isMobileSmall ? 11 : 12,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FB),

      appBar: AppBar(
        automaticallyImplyLeading: false,
        elevation: 0,
        centerTitle: false,
        backgroundColor: cs.surface,
        surfaceTintColor: cs.surface,
        titleSpacing: hPad,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Manajemen User", style: titleStyle),
            const SizedBox(height: 2),
            Text(
              "Kelola akun, role, dan status aktif pengguna",
              style: subStyle,
            ),
          ],
        ),
        actions: [
          // ✅ desktop/tablet: tombol di kanan appbar (lebih cakep & konsisten)
          if (!isMobile)
            Padding(
              padding: EdgeInsets.only(right: hPad),
              child: FilledButton.icon(
                onPressed: () => _showUserDialog(context),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Tambah User'),
                style: FilledButton.styleFrom(
                  backgroundColor: cs.primary,
                  foregroundColor: cs.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          if (isMobile) const SizedBox(width: 6),
        ],
      ),

      // ✅ mobile: pakai FAB
      floatingActionButton: isMobile
          ? FloatingActionButton.extended(
              elevation: 2,
              onPressed: () => _showUserDialog(context),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(isMobileSmall ? 'Tambah' : 'Tambah User'),
              isExtended: !isMobileSmall,
            )
          : null,

      body: RefreshIndicator(
        onRefresh: () async {
          context.read<UserManagementBloc>().add(LoadUsers());
        },
        child: BlocConsumer<UserManagementBloc, UserManagementState>(
          listener: (context, state) {
            if (state is UserManagementFailure) {
              _showAwesomeSnack(
                title: 'Gagal!',
                message: state.error,
                type: ContentType.failure,
              );
            } else if (state is UserManagementActionSuccess) {
              _showAwesomeSnack(
                title: 'Sukses!',
                message: state.message,
                type: ContentType.success,
              );

              // 🔥 INI DIA POSISI YANG DITANYAIN
              // refresh ulang list user setelah create / update
              context.read<UserManagementBloc>().add(LoadUsers());
            }
          },
          builder: (context, state) {
            if (state is UserManagementLoading) {
              return _UserLoadingList(
                padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomSafe),
                radius: sizes.radius,
                isCompact: isMobileSmall,
              );
            }

            if (state is UserManagementLoaded) {
              final filteredUsers = _applySearch(state.users);

              return ListView(
                padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomSafe),
                children: [
                  _SearchBox(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    onClear: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    isCompact: isMobileSmall,
                    radius: sizes.radius,
                  ),
                  const SizedBox(height: 10),

                  if (state.users.isEmpty)
                    _EmptyUserState(
                      onAdd: () => _showUserDialog(context),
                      radius: sizes.radius,
                      isCompact: isMobileSmall,
                    )
                  else if (filteredUsers.isEmpty)
                    const _NoSearchResult()
                  else ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        "Total: ${filteredUsers.length} user",
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.textTheme.bodySmall?.color?.withOpacity(
                            0.75,
                          ),
                        ),
                      ),
                    ),
                    ...filteredUsers.map(
                      (u) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _UserCard(
                          user: u,
                          onEdit: () => _showUserDialog(context, user: u),
                          onDelete: () => _showDeleteConfirmation(context, u),
                          radius: sizes.radius,
                          isCompact: isMobileSmall,
                          isWide: isDesktop || isTablet,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            }

            return const Center(child: Text('Tidak ada data user'));
          },
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final bool isCompact;
  final double radius;

  const _SearchBox({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.isCompact,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Cari nama / username / email / role...',
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            horizontal: isCompact ? 12 : 14,
            vertical: isCompact ? 12 : 14,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 12, right: 6),
            child: Icon(Icons.search_rounded, color: cs.primary),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 40),
          suffixIcon: controller.text.trim().isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  onPressed: onClear,
                  icon: Icon(
                    Icons.close_rounded,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                  ),
                ),
        ),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final User user;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final double radius;
  final bool isCompact;
  final bool isWide;

  const _UserCard({
    required this.user,
    required this.onEdit,
    required this.onDelete,
    required this.radius,
    required this.isCompact,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final isActive = user.isActive;
    final roleName = user.role.name;

    // ✅ di tablet/desktop tombol side, di hp tombol bawah
    final showActionsOnSide = isWide && !isCompact;

    return Card(
      elevation: 0,
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
        ),
        padding: EdgeInsets.all(isCompact ? 12 : 14),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Avatar(name: user.name, isCompact: isCompact),
                SizedBox(width: isCompact ? 10 : 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: isCompact ? 14.5 : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _StatusPill(isActive: isActive, isCompact: isCompact),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: isCompact ? 6 : 8,
                        runSpacing: isCompact ? 6 : 8,
                        children: [
                          _InfoChip(
                            icon: Icons.person_rounded,
                            text: user.username,
                            isCompact: isCompact,
                          ),
                          _InfoChip(
                            icon: Icons.mail_rounded,
                            text: user.email ?? '',
                            isCompact: isCompact,
                          ),
                          _RolePill(text: roleName, isCompact: isCompact),
                          if (user.locationName != null &&
                              user.locationName!.isNotEmpty)
                            _InfoChip(
                              icon: Icons.location_on_rounded,
                              text: 'Lokasi: ${user.locationName}',
                              isCompact: isCompact,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (showActionsOnSide) ...[
                  const SizedBox(width: 10),
                  Column(
                    children: [
                      _IconAction(
                        tooltip: 'Edit',
                        icon: Icons.edit_rounded,
                        onTap: onEdit,
                        isCompact: isCompact,
                      ),
                      const SizedBox(height: 8),
                      _IconAction(
                        tooltip: 'Hapus',
                        icon: Icons.delete_rounded,
                        isDanger: true,
                        onTap: onDelete,
                        isCompact: isCompact,
                      ),
                    ],
                  ),
                ],
              ],
            ),

            if (!showActionsOnSide) ...[
              SizedBox(height: isCompact ? 12 : 14),
              if (isCompact)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      padding: const EdgeInsets.all(6),
                      tooltip: 'Edit',
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_rounded, size: 18),
                      padding: const EdgeInsets.all(6),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                      tooltip: 'Hapus',
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_rounded, size: 18),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_rounded, size: 18),
                        label: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  final bool isCompact;

  const _Avatar({required this.name, required this.isCompact});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final initials = name.trim().isEmpty
        ? "U"
        : name
              .trim()
              .split(RegExp(r"\s+"))
              .take(2)
              .map((e) => e.isNotEmpty ? e[0].toUpperCase() : "")
              .join();

    final double size = isCompact ? 40 : 44;
    final double r = isCompact ? 12 : 14;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r),
        color: cs.primary.withOpacity(0.12),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: cs.primary,
          fontWeight: FontWeight.w900,
          fontSize: isCompact ? 13 : 14,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final bool isActive;
  final bool isCompact;

  const _StatusPill({required this.isActive, required this.isCompact});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = isActive
        ? Colors.green.withOpacity(0.12)
        : Colors.red.withOpacity(0.12);
    final fg = isActive ? Colors.green : Colors.red;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 9 : 10,
        vertical: isCompact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
      ),
      child: Text(
        isActive ? "Aktif" : "Nonaktif",
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: fg,
          fontSize: isCompact ? 10.5 : null,
        ),
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  final String text;
  final bool isCompact;

  const _RolePill({required this.text, required this.isCompact});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: (MediaQuery.of(context).size.width * 0.75).clamp(
          160.0,
          320.0,
        ),
      ),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 9 : 10,
          vertical: isCompact ? 6 : 7,
        ),
        decoration: BoxDecoration(
          color: cs.secondary.withOpacity(0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_user_rounded, size: 14, color: cs.secondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.textTheme.labelSmall?.color?.withOpacity(0.85),
                  fontSize: isCompact ? 10.5 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isCompact;

  const _InfoChip({
    required this.icon,
    required this.text,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final w = MediaQuery.of(context).size.width;
    final maxW = (w * 0.72).clamp(180.0, 360.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 9 : 10,
          vertical: isCompact ? 6 : 7,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.03),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.black.withOpacity(0.55)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: Colors.black.withOpacity(0.70),
                  fontSize: isCompact ? 10.5 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final bool isDanger;
  final VoidCallback onTap;
  final bool isCompact;

  const _IconAction({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.isDanger = false,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final bg = isDanger
        ? Colors.red.withOpacity(0.10)
        : cs.primary.withOpacity(0.10);
    final fg = isDanger ? Colors.red : cs.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Container(
            padding: EdgeInsets.all(isCompact ? 7 : 8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
            ),
            child: Icon(icon, size: isCompact ? 17 : 18, color: fg),
          ),
        ),
      ),
    );
  }
}

class _UserLoadingList extends StatelessWidget {
  final EdgeInsets padding;
  final double radius;
  final bool isCompact;

  const _UserLoadingList({
    required this.padding,
    required this.radius,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView.separated(
      padding: padding,
      itemCount: 7,
      separatorBuilder: (_, __) => SizedBox(height: isCompact ? 10 : 12),
      itemBuilder: (_, __) {
        return Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            height: isCompact ? 90 : 96,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyUserState extends StatelessWidget {
  final VoidCallback onAdd;
  final double radius;
  final bool isCompact;

  const _EmptyUserState({
    required this.onAdd,
    required this.radius,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Card(
        elevation: 0,
        color: cs.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(isCompact ? 18 : 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: isCompact ? 50 : 56,
                height: isCompact ? 50 : 56,
                decoration: BoxDecoration(
                  color: cs.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(isCompact ? 16 : 18),
                ),
                child: Icon(Icons.people_alt_rounded, color: cs.primary),
              ),
              const SizedBox(height: 14),
              Text(
                'Belum ada User',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: isCompact ? 15 : null,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tambahkan user baru untuk mulai mengatur hak akses dan role.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                  fontSize: isCompact ? 12.5 : null,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(isCompact ? 'Tambah User' : 'Tambah User Pertama'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoSearchResult extends StatelessWidget {
  const _NoSearchResult();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
        ),
        child: Column(
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 44,
              color: Colors.black.withOpacity(0.35),
            ),
            const SizedBox(height: 10),
            Text(
              'Tidak ada hasil',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Coba kata kunci lain untuk mencari user.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
