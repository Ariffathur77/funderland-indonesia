import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';

import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_event.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_state.dart';
import 'package:funderland_indonesia/models/role_models.dart';

import 'widgets/role_form_dialog.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// ✅ auth
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

class LevelAksesContent extends StatefulWidget {
  const LevelAksesContent({super.key});

  @override
  State<LevelAksesContent> createState() => _LevelAksesContentState();
}

class _LevelAksesContentState extends State<LevelAksesContent> {
  bool _requested = false;

  // ✅ cache bloc (anti context AppBar/FAB yang kadang gak punya provider)
  RoleManagementBloc? _cachedRoleBloc;

  bool _isSuperadmin(AuthState state) {
    if (state is! AuthAuthenticated) return false;
    final roleName = (state.user.role.name).toString().toLowerCase().trim();
    return roleName == 'superadmin';
  }

  // ✅ ambil bloc aman untuk versi flutter_bloc lama (tanpa maybeOf)
  RoleManagementBloc? _tryGetRoleBloc(BuildContext ctx) {
    try {
      return BlocProvider.of<RoleManagementBloc>(ctx, listen: false);
    } catch (_) {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // ✅ cache sekali dari context halaman (biasanya ini context yang benar)
    _cachedRoleBloc ??= _tryGetRoleBloc(context);
  }

  RoleManagementBloc? _blocOrNull() {
    // ✅ prioritas cache dulu
    return _cachedRoleBloc ?? _tryGetRoleBloc(context);
  }

  // ✅ Snackbar aman (anti "called during build")
  void _showAwesomeSnackSafe({
    required String title,
    required String message,
    required ContentType type,
  }) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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
    });
  }

  void _requestLoadIfAllowed() {
    if (_requested) return;

    final authState = context.read<AuthBloc>().state;
    if (!_isSuperadmin(authState)) return;

    final bloc = _blocOrNull();
    if (bloc == null) {
      // provider belum kepasang / context tidak tepat
      _showAwesomeSnackSafe(
        title: 'Gagal!',
        message:
            'RoleManagementBloc tidak ditemukan. Pastikan BlocProvider<RoleManagementBloc> berada di atas halaman ini.',
        type: ContentType.failure,
      );
      return;
    }

    _requested = true;
    bloc.add(LoadRolesAndPermissions());
  }

  void _showRoleDialog(BuildContext ctx, {Role? role}) {
    final bloc = _blocOrNull();
    if (bloc == null) {
      _showAwesomeSnackSafe(
        title: 'Gagal!',
        message:
            'RoleManagementBloc tidak ditemukan. Pastikan BlocProvider<RoleManagementBloc> berada di atas halaman ini.',
        type: ContentType.failure,
      );
      return;
    }

    final st = bloc.state;
    if (st is! RoleManagementLoaded) {
      _showAwesomeSnackSafe(
        title: 'Info',
        message: 'Data role belum siap. Tunggu loading selesai.',
        type: ContentType.help,
      );
      return;
    }

    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (_) => BlocProvider.value(
        value: bloc, // ✅ inject bloc ke subtree dialog
        child: RoleFormDialog(
          role: role,
          allPermissions: st.allPermissions,
          roleBloc: bloc,
        ),
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext ctx, Role role) {
    final bloc = _blocOrNull();
    if (bloc == null) {
      _showAwesomeSnackSafe(
        title: 'Gagal!',
        message:
            'RoleManagementBloc tidak ditemukan. Pastikan BlocProvider<RoleManagementBloc> berada di atas halaman ini.',
        type: ContentType.failure,
      );
      return;
    }

    final isMobileSmall = ResponsiveHelper.isMobileSmall(ctx);
    final isMobile =
        ResponsiveHelper.isMobile(ctx) || ResponsiveHelper.isMobileSmall(ctx);

    showDialog(
      context: ctx,
      builder: (dialogContext) => AlertDialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: isMobileSmall ? 12 : 18,
          vertical: isMobileSmall ? 14 : 24,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Konfirmasi Hapus'),
        content: Text('Hapus role "${role.name}"?'),
        actions: [
          if (isMobile)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Batal'),
              ),
            )
          else
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
          if (isMobile)
            const SizedBox(height: 10)
          else
            const SizedBox(width: 8),
          SizedBox(
            width: isMobile ? double.infinity : null,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                bloc.add(DeleteRoleRequested(roleId: role.id));
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Hapus'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _requestLoadIfAllowed();
    });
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

    final double hPad = isDesktop ? 18 : (isTablet ? 16 : 14);
    final double topPad = isDesktop ? 16 : 12;
    final double bottomPad = isMobile ? 110 : 22;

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
            Text("Manajemen Level Akses", style: titleStyle),
            const SizedBox(height: 2),
            Text("Kelola role dan permission pengguna", style: subStyle),
          ],
        ),
        actions: [
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, authState) {
              final can = _isSuperadmin(authState);
              if (!can || isMobile) return const SizedBox.shrink();

              return Padding(
                padding: EdgeInsets.only(right: hPad),
                child: FilledButton.icon(
                  onPressed: () => _showRoleDialog(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Role'),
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
              );
            },
          ),
          if (isMobile) const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: isMobile
          ? BlocBuilder<AuthBloc, AuthState>(
              builder: (context, authState) {
                final can = _isSuperadmin(authState);
                if (!can) return const SizedBox.shrink();

                return FloatingActionButton.extended(
                  onPressed: () => _showRoleDialog(context),
                  icon: const Icon(Icons.add),
                  label: Text(isMobileSmall ? 'Tambah' : 'Tambah Role'),
                );
              },
            )
          : null,
      body: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, authState) {
          final canAccess = _isSuperadmin(authState);

          if (!canAccess) {
            return ListView(
              padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomPad),
              children: [_AccessDeniedCard(radius: sizes.radius)],
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              _requested = true;
              final bloc = _blocOrNull();
              if (bloc == null) {
                _showAwesomeSnackSafe(
                  title: 'Gagal!',
                  message:
                      'RoleManagementBloc tidak ditemukan. Pastikan BlocProvider<RoleManagementBloc> berada di atas halaman ini.',
                  type: ContentType.failure,
                );
                return;
              }
              bloc.add(LoadRolesAndPermissions());
            },
            child: BlocConsumer<RoleManagementBloc, RoleManagementState>(
              // ✅ kalau kamu punya MultiBlocProvider yang benar, BlocConsumer ini tetap jalan normal
              listener: (context, state) {
                if (state is RoleManagementFailure) {
                  _showAwesomeSnackSafe(
                    title: 'Gagal!',
                    message: state.error,
                    type: ContentType.failure,
                  );
                } else if (state is RoleManagementActionSuccess) {
                  _showAwesomeSnackSafe(
                    title: 'Sukses!',
                    message: state.message,
                    type: ContentType.success,
                  );
                }
              },
              builder: (context, state) {
                if (state is RoleManagementLoading) {
                  return _ElegantLoading(
                    padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomPad),
                    cardRadius: sizes.radius,
                    isCompact: isMobileSmall,
                  );
                }

                if (state is RoleManagementLoaded) {
                  if (state.roles.isEmpty) {
                    return _EmptyState(
                      onAdd: () => _showRoleDialog(context),
                      radius: sizes.radius,
                      isCompact: isMobileSmall,
                      padding: EdgeInsets.fromLTRB(
                        hPad,
                        topPad,
                        hPad,
                        bottomPad,
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomPad),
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
                }

                return const _EmptyFallback();
              },
            ),
          );
        },
      ),
    );
  }
}

// =======================
// Widgets helper (SELF CONTAINED)
// =======================

class _AccessDeniedCard extends StatelessWidget {
  final double radius;
  const _AccessDeniedCard({required this.radius});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Card(
      elevation: 0,
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.lock_rounded, color: Colors.red),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Akses ditolak',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Halaman ini hanya bisa diakses oleh Superadmin.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.75),
                height: 1.25,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Silakan login menggunakan akun superadmin untuk mengelola Role & Permission.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withOpacity(0.75),
                height: 1.25,
              ),
            ),
          ],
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
            height: isCompact ? 86 : 96,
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

class _RoleCard extends StatefulWidget {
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
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final permissions = widget.role.permissions.map((p) => p.name).toList();
    final int previewCount = widget.isCompact ? 8 : 12;
    final bool canExpand = permissions.length > previewCount;

    final shown = _expanded
        ? permissions
        : permissions.take(previewCount).toList();

    final double pad = widget.isCompact ? 12 : 14;
    final double badge = widget.isCompact ? 40 : 44;

    return Card(
      elevation: 0,
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.radius),
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
        ),
        padding: EdgeInsets.all(pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: badge,
                  height: badge,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      widget.isCompact ? 12 : 14,
                    ),
                    color: cs.primary.withOpacity(0.10),
                  ),
                  child: Icon(
                    Icons.admin_panel_settings_rounded,
                    color: cs.primary,
                    size: widget.isCompact ? 20 : 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.role.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          fontSize: widget.isCompact ? 14.5 : 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        permissions.isEmpty
                            ? 'Tidak ada permission'
                            : '${permissions.length} permission',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.textTheme.bodySmall?.color?.withOpacity(
                            0.7,
                          ),
                          fontWeight: FontWeight.w600,
                          fontSize: widget.isCompact ? 11.5 : 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _IconAction(
                      tooltip: 'Edit',
                      icon: Icons.edit_rounded,
                      onTap: widget.onEdit,
                    ),
                    const SizedBox(width: 6),
                    _IconAction(
                      tooltip: 'Hapus',
                      icon: Icons.delete_rounded,
                      isDanger: true,
                      onTap: widget.onDelete,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (permissions.isNotEmpty) ...[
              Wrap(
                spacing: widget.isCompact ? 6 : 8,
                runSpacing: widget.isCompact ? 6 : 8,
                children: shown
                    .map(
                      (name) => _PermissionChip(
                        text: name,
                        isCompact: widget.isCompact,
                      ),
                    )
                    .toList(),
              ),
              if (canExpand) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                  label: Text(_expanded ? 'Sembunyikan' : 'Lihat semua'),
                  style: TextButton.styleFrom(
                    foregroundColor: cs.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ],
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

  const _IconAction({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.isDanger = false,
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
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
            ),
            child: Icon(icon, size: 18, color: fg),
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

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Container(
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
            fontSize: isCompact ? 10.5 : 11,
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  final double radius;
  final bool isCompact;
  final EdgeInsets padding;

  const _EmptyState({
    required this.onAdd,
    required this.radius,
    required this.isCompact,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return ListView(
      padding: padding,
      children: [
        Card(
          elevation: 0,
          color: cs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Container(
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
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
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
      ],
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
