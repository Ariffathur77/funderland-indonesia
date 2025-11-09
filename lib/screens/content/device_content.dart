import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/models/device.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';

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
    // Load devices when widget initializes
    context.read<DeviceBloc>().add(FetchDevices());
  }

  @override
  Widget build(BuildContext context) {
    return const DeviceView();
  }
}

// Widget View yang berisi seluruh UI dan logika tampilan
class DeviceView extends StatelessWidget {
  const DeviceView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: BlocListener<DeviceBloc, DeviceState>(
        listener: (context, state) {
          if (state is DeviceOperationSuccess) {
            final snackBar = SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Berhasil!',
                message: state.message,
                contentType: ContentType.success,
              ),
            );
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(snackBar);
          } else if (state is DeviceError) {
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 24),
              BlocBuilder<DeviceBloc, DeviceState>(
                builder: (context, state) {
                  if (state is DeviceLoading && state is! DeviceLoaded) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  if (state is DeviceLoaded) {
                    if (state.devices.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32.0),
                          child: Text("Belum ada device. Silakan tambahkan."),
                        ),
                      );
                    }
                    // LayoutBuilder digunakan di sini untuk menentukan layout
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth > 1000) {
                          return _buildDesktopView(context, state.devices);
                        } else {
                          return _buildCardLayout(context, state.devices);
                        }
                      },
                    );
                  }
                  if (state is DeviceError) {
                    return Center(child: Text(state.error));
                  }
                  return const Center(child: Text("Memuat data..."));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          "Device Management",
          style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        ElevatedButton.icon(
          onPressed: () => _showAddOrEditDeviceDialog(context),
          icon: Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: const Icon(Icons.add),
          ),
          label: const Text("Add Device"),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopView(BuildContext context, List<Device> devices) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(Colors.grey.shade50),
        headingTextStyle: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          color: Colors.black54,
        ),
        dataTextStyle: GoogleFonts.poppins(),
        columns: const [
          DataColumn(label: Text('No')),
          DataColumn(label: Text('Name')),
          DataColumn(label: Text('Description')),
          DataColumn(label: Text('API Key')),
          DataColumn(label: Text('Actions')),
        ],
        rows: devices
            .map(
              (device) => DataRow(
                cells: [
                  DataCell(Text(device.id.toString())),
                  DataCell(Text(device.name)),
                  DataCell(Text(device.description ?? '-')),
                  DataCell(
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            device.apiKey,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: const Icon(
                              Icons.copy,
                              size: 16,
                              color: Colors.grey,
                            ),
                          ),
                          tooltip: 'Salin API Key',
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: device.apiKey),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("API Key disalin!")),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  DataCell(
                    Row(
                      children: [
                        IconButton(
                          icon: Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: const Icon(
                              Icons.edit_outlined,
                              color: Colors.orange,
                            ),
                          ),
                          tooltip: 'Edit Device',
                          onPressed: () => _showAddOrEditDeviceDialog(
                            context,
                            device: device,
                          ),
                        ),
                        IconButton(
                          icon: Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                          ),
                          tooltip: 'Hapus Device',
                          onPressed: () =>
                              _showDeleteConfirmDialog(context, device),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildCardLayout(BuildContext context, List<Device> devices) {
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: devices.asMap().entries.map((entry) {
        // Gunakan .asMap().entries
        final index = entry.key;
        final device = entry.value;
        return SizedBox(
          width: 400,
          // Kirim index ke dalam kartu
          child: _buildDeviceCard(context, device: device, index: index),
        );
      }).toList(),
    );
  }

  Widget _buildDeviceCard(
    BuildContext context, {
    required Device device,
    required int index,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    device.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        child: const Icon(
                          Icons.edit_outlined,
                          color: Colors.orange,
                          size: 20,
                        ),
                      ),
                      onPressed: () =>
                          _showAddOrEditDeviceDialog(context, device: device),
                    ),
                    IconButton(
                      icon: Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        child: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                          size: 20,
                        ),
                      ),
                      onPressed: () =>
                          _showDeleteConfirmDialog(context, device),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            _buildDetailRow("No", '${index + 1}'),
            if (device.description != null && device.description!.isNotEmpty)
              _buildDetailRow("Description", device.description!),
            _buildDetailRow("API Key", device.apiKey),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text("$label:", style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(child: SelectableText(value)),
        ],
      ),
    );
  }

  void _showAddOrEditDeviceDialog(BuildContext context, {Device? device}) {
    final isEditing = device != null;
    final nameController = TextEditingController(text: device?.name ?? '');
    final descController = TextEditingController(
      text: device?.description ?? '',
    );

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            isEditing ? 'Edit Device' : 'Tambah Device Baru',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 18,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Device Name',
                  prefixIcon: Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: const Icon(Icons.devices_other_outlined),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                decoration: InputDecoration(
                  labelText: 'Description (Optional)',
                  prefixIcon: Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: const Icon(Icons.description_outlined),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          actions: [
            TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.pop(dialogContext),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Simpan'),
              onPressed: () {
                if (isEditing) {
                  context.read<DeviceBloc>().add(
                    UpdateDevice(
                      deviceId: device.id,
                      name: nameController.text,
                      description: descController.text,
                    ),
                  );
                } else {
                  context.read<DeviceBloc>().add(
                    AddDevice(
                      name: nameController.text,
                      description: descController.text,
                    ),
                  );
                }
                Navigator.pop(dialogContext);
              },
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, Device device) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Konfirmasi Hapus'),
        content: Text(
          'Apakah Anda yakin ingin menghapus device "${device.name}"?',
        ),
        actions: [
          TextButton(
            child: const Text('Batal'),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
            onPressed: () {
              context.read<DeviceBloc>().add(DeleteDevice(deviceId: device.id));
              Navigator.of(dialogContext).pop();
            },
          ),
        ],
      ),
    );
  }
}
