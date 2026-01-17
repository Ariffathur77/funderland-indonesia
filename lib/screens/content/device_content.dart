import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/models/device.dart';
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:google_fonts/google_fonts.dart';

// ✅ app_responsive (JANGAN DIUBAH)
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// Widget utama yang menggunakan BLoC global
class DeviceContent extends StatefulWidget {
  const DeviceContent({super.key});

  @override
  State<DeviceContent> createState() => _DeviceContentState();
}

class _DeviceContentState extends State<DeviceContent> {
  @override
  void initState() {
    super.initState();
    context.read<DeviceBloc>().add(FetchDevices());
  }

  @override
  Widget build(BuildContext context) {
    return const DeviceView();
  }
}

class DeviceView extends StatefulWidget {
  const DeviceView({super.key});

  @override
  State<DeviceView> createState() => _DeviceViewState();
}

class _DeviceViewState extends State<DeviceView> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _snackAwesome({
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

  void _copyApiKey(String apiKey) async {
    await Clipboard.setData(ClipboardData(text: apiKey));
    if (!mounted) return;
    _snackAwesome(
      title: "Tersalin",
      message: "API Key berhasil disalin ke clipboard",
      type: ContentType.success,
    );
  }

  List<Device> _applySearch(List<Device> devices) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return devices;

    return devices.where((d) {
      final name = d.name.toLowerCase();
      final desc = d.description.toLowerCase();
      final key = d.apiKey.toLowerCase();
      final id = d.id.toString();
      return name.contains(q) ||
          desc.contains(q) ||
          key.contains(q) ||
          id.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final sizes = AppSizes.of(context);

    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isTablet = ResponsiveHelper.isTablet(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    // ✅ mapping sesuai app_responsive.dart kamu
    final double pad = sizes.hPadding; // horizontal padding token
    final double gap = sizes.gapMd; // spacing default

    final EdgeInsets pagePad = EdgeInsets.fromLTRB(
      pad,
      16,
      pad,
      110, // space untuk FAB
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FB),

      // ✅ Tanpa tombol kembali
      appBar: AppBar(
        automaticallyImplyLeading: false,
        elevation: 0,
        backgroundColor: cs.surface,
        surfaceTintColor: cs.surface,
        titleSpacing: pad,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Device Management",
              style: GoogleFonts.poppins(
                fontSize: isMobileSmall ? 16 : 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              "Kelola device & API Key untuk integrasi sistem",
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withOpacity(0.70),
              ),
            ),
          ],
        ),
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOrEditDeviceDialog(context),
        icon: Icon(Icons.add_rounded),
        label: Text(isMobileSmall ? "Add" : "Add Device"),
      ),

      body: BlocListener<DeviceBloc, DeviceState>(
        listener: (context, state) {
          if (state is DeviceOperationSuccess) {
            _snackAwesome(
              title: 'Berhasil!',
              message: state.message,
              type: ContentType.success,
            );
          } else if (state is DeviceError) {
            _snackAwesome(
              title: 'Gagal!',
              message: state.error,
              type: ContentType.failure,
            );
          }
        },
        child: RefreshIndicator(
          onRefresh: () async {
            context.read<DeviceBloc>().add(FetchDevices());
          },
          child: BlocBuilder<DeviceBloc, DeviceState>(
            builder: (context, state) {
              final isLoading = state is DeviceLoading;
              final devices = state is DeviceLoaded
                  ? state.devices
                  : <Device>[];

              Widget body = ListView(
                padding: pagePad,
                children: [
                  _HeaderCard(
                    searchController: _searchController,
                    onChanged: (_) => setState(() {}),
                    onClear: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  ),
                  SizedBox(height: gap),

                  if (isLoading && devices.isEmpty) ...[
                    if (isDesktop)
                      _DesktopShimmerTable()
                    else
                      _MobileShimmerCards(),
                  ] else if (state is DeviceError) ...[
                    _ErrorState(
                      message: state.error,
                      onRetry: () =>
                          context.read<DeviceBloc>().add(FetchDevices()),
                    ),
                  ] else if (!isLoading && devices.isEmpty) ...[
                    _EmptyState(
                      onAdd: () => _showAddOrEditDeviceDialog(context),
                    ),
                  ] else ...[
                    Builder(
                      builder: (_) {
                        final filtered = _applySearch(devices);
                        if (filtered.isEmpty) return const _NoSearchResult();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  "Total: ${filtered.length} device",
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: theme.textTheme.bodySmall?.color
                                        ?.withOpacity(0.75),
                                  ),
                                ),
                                const Spacer(),
                                if (_searchController.text.trim().isNotEmpty)
                                  Flexible(
                                    child: Text(
                                      "Filter: “${_searchController.text.trim()}”",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .textTheme
                                                .bodySmall
                                                ?.color
                                                ?.withOpacity(0.65),
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            if (isDesktop)
                              _buildDesktopView(context, filtered)
                            else
                              _buildResponsiveCards(context, filtered),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              );

              // ✅ max width biar rapi di layar besar
              if (isDesktop) {
                body = Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: body,
                  ),
                );
              } else if (isTablet) {
                body = Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: body,
                  ),
                );
              }

              return body;
            },
          ),
        ),
      ),
    );
  }

  // =========================
  // DESKTOP TABLE
  // =========================
  Widget _buildDesktopView(BuildContext context, List<Device> devices) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
          color: Theme.of(context).colorScheme.surface,
        ),
        padding: const EdgeInsets.all(10),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowHeight: 52,
            dataRowMinHeight: 58,
            dataRowMaxHeight: 72,
            headingRowColor: WidgetStateProperty.all(
              Colors.black.withOpacity(0.03),
            ),
            headingTextStyle: GoogleFonts.poppins(
              fontWeight: FontWeight.w700,
              color: Colors.black.withOpacity(0.65),
            ),
            dataTextStyle: GoogleFonts.poppins(),
            columns: const [
              DataColumn(label: Text('No')),
              DataColumn(label: Text('Name')),
              DataColumn(label: Text('Description')),
              DataColumn(label: Text('API Key')),
              DataColumn(label: Text('Actions')),
            ],
            rows: devices.asMap().entries.map((entry) {
              final idx = entry.key + 1;
              final device = entry.value;

              return DataRow(
                cells: [
                  DataCell(Text('$idx')),
                  DataCell(
                    Text(
                      device.name,
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 260,
                      child: Text(
                        device.description.trim().isEmpty
                            ? '-'
                            : device.description,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 340,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              device.apiKey,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _IconAction(
                            tooltip: 'Copy API Key',
                            icon: Icons.copy_rounded,
                            onTap: () => _copyApiKey(device.apiKey),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    Row(
                      children: [
                        _IconAction(
                          tooltip: 'Edit',
                          icon: Icons.edit_rounded,
                          onTap: () => _showAddOrEditDeviceDialog(
                            context,
                            device: device,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _IconAction(
                          tooltip: 'Hapus',
                          icon: Icons.delete_rounded,
                          isDanger: true,
                          onTap: () =>
                              _showDeleteConfirmDialog(context, device),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  // =========================
  // RESPONSIVE CARDS
  // mobile: 1 kolom (list)
  // tablet: 2 kolom (grid)
  // =========================
  Widget _buildResponsiveCards(BuildContext context, List<Device> devices) {
    final sizes = AppSizes.of(context);
    final isTablet = ResponsiveHelper.isTablet(context);

    final double gap = sizes.gapMd;

    if (!isTablet) {
      // ✅ mobile: 1 kolom full width
      return Column(
        children: devices.asMap().entries.map((entry) {
          final i = entry.key;
          final d = entry.value;

          return Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: SizedBox(
              width: double.infinity,
              child: _buildDeviceCard(context, device: d, index: i),
            ),
          );
        }).toList(),
      );
    }

    // ✅ tablet: 2 kolom
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: devices.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: gap,
        mainAxisSpacing: gap,
        childAspectRatio: 1.55,
      ),
      itemBuilder: (context, index) {
        final d = devices[index];
        return _buildDeviceCard(context, device: d, index: index);
      },
    );
  }

  Widget _buildDeviceCard(
    BuildContext context, {
    required Device device,
    required int index,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(sizes.radius),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(sizes.radius),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
          color: cs.surface,
        ),
        padding: EdgeInsets.all(sizes.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _DeviceAvatar(name: device.name),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    device.name,
                    style: GoogleFonts.poppins(
                      fontSize: isMobileSmall ? 14 : 16,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _IconAction(
                  tooltip: 'Edit',
                  icon: Icons.edit_rounded,
                  onTap: () =>
                      _showAddOrEditDeviceDialog(context, device: device),
                ),
                const SizedBox(width: 8),
                _IconAction(
                  tooltip: 'Hapus',
                  icon: Icons.delete_rounded,
                  isDanger: true,
                  onTap: () => _showDeleteConfirmDialog(context, device),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Divider(color: theme.dividerColor.withOpacity(0.12)),
            const SizedBox(height: 10),

            _kv(context, "No", "${index + 1}"),
            if (device.description.trim().isNotEmpty)
              _kv(context, "Description", device.description.trim()),

            const SizedBox(height: 10),

            Text(
              "API Key",
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: Colors.black.withOpacity(0.55),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.03),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      device.apiKey,
                      maxLines: 1,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _IconAction(
                    tooltip: 'Copy',
                    icon: Icons.copy_rounded,
                    onTap: () => _copyApiKey(device.apiKey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v) {
    final theme = Theme.of(context);
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: isMobileSmall ? 78 : 92,
            child: Text(
              "$k:",
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.black.withOpacity(0.55),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.black.withOpacity(0.80),
                fontSize: sizes.body,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================
  // DIALOGS (RESPONSIVE)
  // =========================
  void _showAddOrEditDeviceDialog(BuildContext context, {Device? device}) {
    final isEditing = device != null;
    final nameController = TextEditingController(text: device?.name ?? '');
    final descController = TextEditingController(
      text: device?.description ?? '',
    );
    final apiKeyController = TextEditingController(
      text: (device?.apiKey ?? '').trim(),
    );

    final cs = Theme.of(context).colorScheme;

    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile = ResponsiveHelper.isMobile(context) || isMobileSmall;
    final isDesktop = ResponsiveHelper.isDesktop(context);

    final double maxDialogWidth = isDesktop ? 560 : 680;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: isMobileSmall ? 12 : 18,
            vertical: isMobileSmall ? 14 : 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
          actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          title: Text(
            isEditing ? 'Edit Device' : 'Tambah Device Baru',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxDialogWidth),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Device Name',
                      prefixIcon: Icon(
                        Icons.devices_other_rounded,
                        color: cs.primary,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      filled: true,
                      fillColor: Colors.black.withOpacity(0.03),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: apiKeyController,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[A-Za-z0-9_\-\.]'),
                      ),
                      TextInputFormatter.withFunction((oldValue, newValue) {
                        return newValue.copyWith(
                          text: newValue.text.toUpperCase(),
                        );
                      }),
                    ],
                    decoration: InputDecoration(
                      labelText: 'API Key (Manual)',
                      helperText: 'Wajib diisi. Gunakan A-Z 0-9 _ - .',
                      prefixIcon: Icon(
                        Icons.vpn_key_rounded,
                        color: cs.primary,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      filled: true,
                      fillColor: Colors.black.withOpacity(0.03),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: descController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Description (Optional)',
                      prefixIcon: Icon(
                        Icons.description_rounded,
                        color: cs.primary,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      filled: true,
                      fillColor: Colors.black.withOpacity(0.03),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (isMobile) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: cs.primary,
                    foregroundColor: cs.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    final name = nameController.text.trim();
                    final desc = descController.text.trim();
                    final apiKey = apiKeyController.text.trim().toUpperCase();

                    if (name.isEmpty) {
                      _snackAwesome(
                        title: "Validasi",
                        message: "Nama device tidak boleh kosong",
                        type: ContentType.warning,
                      );
                      return;
                    }

                    if (apiKey.isEmpty) {
                      _snackAwesome(
                        title: "Validasi",
                        message: "API Key wajib diisi (manual).",
                        type: ContentType.warning,
                      );
                      return;
                    }

                    if (isEditing) {
                      context.read<DeviceBloc>().add(
                        UpdateDevice(
                          deviceId: device.id,
                          name: name,
                          description: desc,
                          apiKey: apiKey,
                        ),
                      );
                    } else {
                      context.read<DeviceBloc>().add(
                        AddDevice(
                          name: name,
                          description: desc,
                          apiKey: apiKey,
                        ),
                      );
                    }

                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Simpan'),
                ),
              ),
            ] else ...[
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: cs.primary,
                  foregroundColor: cs.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  final name = nameController.text.trim();
                  final desc = descController.text.trim();
                  final apiKey = apiKeyController.text.trim().toUpperCase();

                  if (name.isEmpty) {
                    _snackAwesome(
                      title: "Validasi",
                      message: "Nama device tidak boleh kosong",
                      type: ContentType.warning,
                    );
                    return;
                  }

                  if (apiKey.isEmpty) {
                    _snackAwesome(
                      title: "Validasi",
                      message: "API Key wajib diisi (manual).",
                      type: ContentType.warning,
                    );
                    return;
                  }

                  if (isEditing) {
                    context.read<DeviceBloc>().add(
                      UpdateDevice(
                        deviceId: device.id,
                        name: name,
                        description: desc,
                        apiKey: apiKey,
                      ),
                    );
                  } else {
                    context.read<DeviceBloc>().add(
                      AddDevice(name: name, description: desc, apiKey: apiKey),
                    );
                  }

                  Navigator.pop(dialogContext);
                },
                child: const Text('Simpan'),
              ),
            ],
          ],
        );
      },
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, Device device) {
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile = ResponsiveHelper.isMobile(context) || isMobileSmall;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: isMobileSmall ? 12 : 18,
          vertical: isMobileSmall ? 14 : 24,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Konfirmasi Hapus'),
        content: Text(
          'Apakah Anda yakin ingin menghapus device "${device.name}"?',
        ),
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
              child: const Text('Batal'),
              onPressed: () => Navigator.of(dialogContext).pop(),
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Hapus'),
              onPressed: () {
                context.read<DeviceBloc>().add(
                  DeleteDevice(deviceId: device.id),
                );
                Navigator.of(dialogContext).pop();
              },
            ),
          ),
        ],
      ),
    );
  }
}

// =========================
// UI COMPONENTS
// =========================

class _HeaderCard extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _HeaderCard({
    required this.searchController,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final sizes = AppSizes.of(context);

    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);

    // ✅ sesuai token
    final double pad = sizes.cardPadding;
    final double gap = sizes.gapMd;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(sizes.radius),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(sizes.radius),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
          color: cs.surface,
        ),
        padding: EdgeInsets.all(pad),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: cs.primary.withOpacity(0.12),
                  ),
                  child: Icon(Icons.memory_rounded, color: cs.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Daftar Device",
                    style: GoogleFonts.poppins(
                      fontSize: isMobileSmall ? 14 : 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: gap),
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.03),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
              ),
              child: TextField(
                controller: searchController,
                onChanged: onChanged,
                decoration: InputDecoration(
                  hintText: "Cari device (name/desc/api key/id)...",
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: pad,
                    vertical: isMobileSmall ? 12 : 14,
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 12, right: 6),
                    child: Icon(Icons.search_rounded, color: cs.primary),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 40),
                  suffixIcon: searchController.text.trim().isEmpty
                      ? null
                      : IconButton(
                          tooltip: "Clear",
                          icon: Icon(
                            Icons.close_rounded,
                            color: Colors.black.withOpacity(0.55),
                          ),
                          onPressed: onClear,
                        ),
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

class _DeviceAvatar extends StatelessWidget {
  final String name;
  const _DeviceAvatar({required this.name});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final initials = name.trim().isEmpty
        ? "D"
        : name
              .trim()
              .split(RegExp(r"\s+"))
              .take(2)
              .map((e) => e.isNotEmpty ? e[0].toUpperCase() : "")
              .join();

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: cs.primary.withOpacity(0.12),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(color: cs.primary, fontWeight: FontWeight.w900),
      ),
    );
  }
}

// =========================
// STATES UI
// =========================

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
          color: cs.surface,
        ),
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: cs.primary.withOpacity(0.12),
              ),
              child: Icon(Icons.devices_other_rounded, color: cs.primary),
            ),
            const SizedBox(height: 14),
            Text(
              "Belum ada device",
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "Tambahkan device baru untuk menghasilkan API Key integrasi.",
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.70),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text("Tambah Device"),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
          color: cs.surface,
        ),
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 42,
              color: Colors.red.withOpacity(0.8),
            ),
            const SizedBox(height: 10),
            Text(
              "Terjadi kesalahan",
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.70),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text("Coba Lagi"),
            ),
          ],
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
    final cs = theme.colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
          color: cs.surface,
        ),
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 44,
              color: Colors.black.withOpacity(0.35),
            ),
            const SizedBox(height: 10),
            Text(
              "Tidak ada hasil",
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "Coba kata kunci lain untuk mencari device.",
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.70),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================
// LOADING SHIMMER
// =========================

class _DesktopShimmerTable extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    try {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey.withOpacity(0.2)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.03),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: List.generate(
                  5,
                  (i) => Expanded(
                    child: Text(
                      ['No', 'Name', 'Description', 'API Key', 'Actions'][i],
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        color: Colors.black.withOpacity(0.55),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ...List.generate(5, (_) => ShimmerWidgets.deviceTableRowShimmer()),
          ],
        ),
      );
    } catch (_) {
      return const Center(child: CircularProgressIndicator());
    }
  }
}

class _MobileShimmerCards extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final double gap = sizes.gapMd;

    try {
      return Column(
        children: List.generate(
          6,
          (_) => Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: ShimmerWidgets.deviceCardShimmer(),
          ),
        ),
      );
    } catch (_) {
      return const Center(child: CircularProgressIndicator());
    }
  }
}
