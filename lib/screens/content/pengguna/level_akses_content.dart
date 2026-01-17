import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';

import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'widgets/role_form_dialog.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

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
        barrierDismissible: false,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Konfirmasi Hapus'),
        content: Text('Hapus role "${role.name}"?'),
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
              context.read<RoleManagementBloc>().add(
                DeleteRoleRequested(roleId: role.id),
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

    final double hPad = isDesktop ? 20 : 16;
    final double listTopPad = isDesktop ? 16 : 14;
    final double fabBottomPad = isMobile ? 110 : 120;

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

      // ✅ NO BACK BUTTON
      appBar: AppBar(
        automaticallyImplyLeading: false,
        elevation: 0,
        centerTitle: false,
        backgroundColor: cs.surface,
        surfaceTintColor: cs.surface,
        titleSpacing: hPad.toDouble(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Manajemen Level Akses", style: titleStyle),
            const SizedBox(height: 2),
            Text("Kelola role dan permission pengguna", style: subStyle),
          ],
        ),
        actions: [
          // optional action placeholder (biar appbar balance di tablet/desktop)
          if (isDesktop || isTablet) const SizedBox(width: 8),
        ],
      ),

      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          right: isDesktop ? 6 : 0,
          bottom: isMobileSmall ? 0 : 0,
        ),
        child: FloatingActionButton.extended(
          elevation: 2,
          onPressed: () => _showRoleDialog(context),
          icon: Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: const Icon(Icons.add),
          ),
          // ✅ label dipendekin di mobile kecil biar ga makan tempat
          label: Text(isMobileSmall ? 'Tambah' : 'Tambah Role'),
          // ✅ mini untuk hp kecil biar ga nutup konten
          isExtended: !isMobileSmall,
        ),
      ),

      body: RefreshIndicator(
        onRefresh: () async {
          context.read<RoleManagementBloc>().add(LoadRolesAndPermissions());
        },
        child: BlocConsumer<RoleManagementBloc, RoleManagementState>(
          listener: (context, state) {
            if (state is RoleManagementFailure) {
              _showAwesomeSnack(
                title: 'Gagal!',
                message: state.error,
                type: ContentType.failure,
              );
            } else if (state is RoleManagementActionSuccess) {
              _showAwesomeSnack(
                title: 'Sukses!',
                message: state.message,
                type: ContentType.success,
              );
            }
          },
          builder: (context, state) {
            if (state is RoleManagementLoading) {
              return _ElegantLoading(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  listTopPad,
                  hPad,
                  fabBottomPad,
                ),
                cardRadius: sizes.radius,
                isCompact: isMobileSmall,
              );
            }

            if (state is RoleManagementLoaded) {
              if (state.roles.isEmpty) {
                return _EmptyState(
                  onAdd: () => _showRoleDialog(context),
                  maxWidth: isDesktop ? 560 : double.infinity,
                  radius: sizes.radius,
                  isCompact: isMobileSmall,
                );
              }

              final list = ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  listTopPad,
                  hPad,
                  fabBottomPad,
                ),
                itemCount: state.roles.length,
                separatorBuilder: (_, __) =>
                    SizedBox(height: isMobileSmall ? 10 : 12),
                itemBuilder: (context, index) {
                  final role = state.roles[index];
                  return _RoleCard(
                    role: role,
                    onEdit: () => _showRoleDialog(context, role: role),
                    onDelete: () => _showDeleteConfirmation(context, role),
                    radius: sizes.radius,
                    isCompact: isMobileSmall,
                  );
                },
              );

              // ✅ di desktop/tablet, center + maxWidth biar rapi
              if (isDesktop || isTablet) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: list,
                  ),
                );
              }

              return list;
            }

            return const _EmptyFallback();
          },
        ),
      ),
    );
  }
}

class _ElegantLoading extends StatelessWidget {
  final EdgeInsets padding;
  final double cardRadius;
  final bool isCompact;

  const _ElegantLoading({
    required this.padding,
    required this.cardRadius,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView.separated(
      padding: padding,
      itemCount: 6,
      separatorBuilder: (_, __) => SizedBox(height: isCompact ? 10 : 12),
      itemBuilder: (_, __) {
        return Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            height: isCompact ? 84 : 92,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(cardRadius),
              border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
            ),
          ),
        );
      },
    );
  }
}

class _RoleCard extends StatelessWidget {
  final Role role;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final double radius;
  final bool isCompact;

  const _RoleCard({
    required this.role,
    required this.onEdit,
    required this.onDelete,
    required this.radius,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final permissions = role.permissions.map((p) => p.name).toList();

    final double pad = isCompact ? 12 : 14;
    final double badge = isCompact ? 40 : 44;
    final double badgeRadius = isCompact ? 12 : 14;
    final double actionPad = isCompact ? 7 : 8;
    final double actionIcon = isCompact ? 17 : 18;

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
        padding: EdgeInsets.all(pad),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left icon badge
            Container(
              width: badge,
              height: badge,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(badgeRadius),
                color: cs.primary.withOpacity(0.10),
              ),
              child: Icon(
                Icons.admin_panel_settings_rounded,
                color: cs.primary,
                size: isCompact ? 20 : 22,
              ),
            ),
            SizedBox(width: isCompact ? 10 : 12),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          role.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: isCompact ? 14.5 : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      _IconAction(
                        tooltip: 'Edit',
                        icon: Icons.edit_rounded,
                        onTap: onEdit,
                        pad: actionPad,
                        iconSize: actionIcon,
                      ),
                      const SizedBox(width: 6),
                      _IconAction(
                        tooltip: 'Hapus',
                        icon: Icons.delete_rounded,
                        isDanger: true,
                        onTap: onDelete,
                        pad: actionPad,
                        iconSize: actionIcon,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  Text(
                    permissions.isEmpty
                        ? 'Tidak ada permission'
                        : '${permissions.length} permission',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                      fontWeight: FontWeight.w600,
                      fontSize: isCompact ? 11.5 : null,
                    ),
                  ),
                  SizedBox(height: isCompact ? 8 : 10),

                  if (permissions.isNotEmpty)
                    Wrap(
                      spacing: isCompact ? 6 : 8,
                      runSpacing: isCompact ? 6 : 8,
                      children: permissions
                          .take(isCompact ? 8 : 10)
                          .map(
                            (name) => _PermissionChip(
                              text: name,
                              isCompact: isCompact,
                            ),
                          )
                          .toList(),
                    ),
                  if (permissions.length > (isCompact ? 8 : 10)) ...[
                    const SizedBox(height: 8),
                    Text(
                      '+${permissions.length - (isCompact ? 8 : 10)} permission lainnya',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.textTheme.bodySmall?.color?.withOpacity(
                          0.6,
                        ),
                        fontWeight: FontWeight.w600,
                        fontSize: isCompact ? 11.5 : null,
                      ),
                    ),
                  ],
                ],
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

  final double pad;
  final double iconSize;

  const _IconAction({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.isDanger = false,
    this.pad = 8,
    this.iconSize = 18,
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
            padding: EdgeInsets.all(pad),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
            ),
            child: Icon(icon, size: iconSize, color: fg),
          ),
        ),
      ),
    );
  }
}

class _PermissionChip extends StatelessWidget {
  final String text;
  final bool isCompact;

  const _PermissionChip({required this.text, required this.isCompact});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 9 : 10,
        vertical: isCompact ? 6 : 7,
      ),
      decoration: BoxDecoration(
        color: cs.secondary.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.textTheme.labelSmall?.color?.withOpacity(0.85),
          fontSize: isCompact ? 10.5 : null,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  final double maxWidth;
  final double radius;
  final bool isCompact;

  const _EmptyState({
    required this.onAdd,
    required this.maxWidth,
    required this.radius,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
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
                    child: Icon(
                      Icons.admin_panel_settings_rounded,
                      color: cs.primary,
                      size: isCompact ? 22 : 24,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Belum ada Role',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: isCompact ? 15 : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tambahkan role untuk mengatur akses fitur dan permission pengguna.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.textTheme.bodyMedium?.color?.withOpacity(
                        0.7,
                      ),
                      fontSize: isCompact ? 12.5 : null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: Text(isCompact ? 'Tambah' : 'Tambah Role Pertama'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyFallback extends StatelessWidget {
  const _EmptyFallback();

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Tidak ada data role'));
  }
}
