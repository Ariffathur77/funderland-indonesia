import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

// Import yang diperlukan
import 'package:funderland_indonesia/api/api_service.dart';
import 'package:funderland_indonesia/models/event_location.dart';

// Widget utama yang menyediakan BLoC
class LokasiEventContent extends StatelessWidget {
  const LokasiEventContent({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          EventLocationBloc(apiService: context.read<ApiService>())
            ..add(FetchLocations()),
      child: const LokasiEventView(),
    );
  }
}

// Widget View yang berisi UI dan terhubung ke BLoC
class LokasiEventView extends StatelessWidget {
  const LokasiEventView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocListener<EventLocationBloc, EventLocationState>(
        listener: (context, state) {
          if (state is LocationOperationSuccess) {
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
          } else if (state is LocationError) {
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
        child: BlocBuilder<EventLocationBloc, EventLocationState>(
          builder: (context, state) {
            if (state is LocationLoading && state is! LocationLoaded) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is LocationLoaded) {
              return _buildMainLayout(context, state.locations);
            }
            if (state is LocationError) {
              return Center(child: Text('Error: ${state.error}'));
            }
            return const Center(child: Text("Memuat data lokasi..."));
          },
        ),
      ),
    );
  }

  Widget _buildMainLayout(BuildContext context, List<EventLocation> locations) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 600;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, isMobile),
              const SizedBox(height: 20),
              isMobile
                  ? _buildMobileList(context, locations)
                  : _buildStylishDesktopTable(context, locations, constraints),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          "Lokasi Event",
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        if (isMobile)
          ElevatedButton(
            onPressed: () => _showAddOrEditLocationDialog(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              padding: const EdgeInsets.all(12),
            ),
            child: const Icon(Icons.add, size: 24),
          )
        else
          ElevatedButton.icon(
            onPressed: () => _showAddOrEditLocationDialog(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text("Tambah Lokasi"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMobileList(BuildContext context, List<EventLocation> locations) {
    return Column(
      children: locations.asMap().entries.map((entry) {
        final index = entry.key;
        final location = entry.value;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.grey.shade200,
              child: Text(
                "${index + 1}",
                style: TextStyle(
                  color: Colors.grey.shade800,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            title: InkWell(
              onTap: () => _openMap(location.latitude, location.longitude),
              child: Text(
                location.name,
                style: GoogleFonts.poppins(color: Colors.blue),
              ),
            ),
            subtitle: Text(
              location.address,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Wrap(
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.orange),
                  onPressed: () =>
                      _showAddOrEditLocationDialog(context, location: location),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _showDeleteConfirmDialog(context, location),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStylishDesktopTable(
    BuildContext context,
    List<EventLocation> locations,
    BoxConstraints constraints,
  ) {
    final headerStyle = GoogleFonts.poppins(
      fontWeight: FontWeight.w600,
      color: Colors.black87,
      fontSize: 14,
    );
    final cellStyle = GoogleFonts.poppins(fontSize: 14);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      elevation: 3,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: DataTable(
            headingRowColor: MaterialStatePropertyAll(Colors.grey.shade100),
            headingTextStyle: headerStyle,
            dataTextStyle: cellStyle,
            columns: const [
              DataColumn(label: Text('No')),
              DataColumn(label: Text('Nama Lokasi')),
              DataColumn(label: Text('Alamat')),
              DataColumn(label: Text('Aksi')),
            ],
            rows: locations.asMap().entries.map((entry) {
              final index = entry.key;
              final location = entry.value;
              return DataRow(
                cells: [
                  DataCell(Text('${index + 1}')),
                  DataCell(
                    InkWell(
                      onTap: () =>
                          _openMap(location.latitude, location.longitude),
                      child: Text(
                        location.name,
                        style: const TextStyle(color: Colors.blue),
                      ),
                    ),
                  ),
                  DataCell(Text(location.address)),
                  DataCell(
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.orange),
                          onPressed: () => _showAddOrEditLocationDialog(
                            context,
                            location: location,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () =>
                              _showDeleteConfirmDialog(context, location),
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

  Future<void> _openMap(double latitude, double longitude) async {
    final Uri googleMapsUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=',
    );
    if (!await launchUrl(googleMapsUrl)) {
      throw Exception('Tidak bisa membuka peta');
    }
  }

  void _showAddOrEditLocationDialog(
    BuildContext context, {
    EventLocation? location,
  }) {
    final isEditing = location != null;
    final nameController = TextEditingController(text: location?.name ?? '');
    final addressController = TextEditingController(
      text: location?.address ?? '',
    );
    final latController = TextEditingController(
      text: location?.latitude.toString() ?? '',
    );
    final lonController = TextEditingController(
      text: location?.longitude.toString() ?? '',
    );

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            isEditing ? 'Edit Lokasi' : 'Tambah Lokasi Baru',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10), // Sedikit jarak dari judul
                // --- TextField untuk Nama Lokasi (Dipercantik) ---
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Nama Lokasi',
                    prefixIcon: const Icon(Icons.location_city),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                  ),
                ),
                const SizedBox(height: 16),

                // --- TextField untuk Alamat (Dipercantik) ---
                TextField(
                  controller: addressController,
                  decoration: InputDecoration(
                    labelText: 'Alamat Lengkap',
                    prefixIcon: const Icon(Icons.location_on_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                  ),
                ),
                const SizedBox(height: 16),

                // --- TextField untuk Latitude (Dipercantik) ---
                TextField(
                  controller: latController,
                  decoration: InputDecoration(
                    labelText: 'Latitude',
                    prefixIcon: const Icon(Icons.explore_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                  ),
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: true,
                  ), // Keyboard untuk angka desimal
                ),
                const SizedBox(height: 16),

                // --- TextField untuk Longitude (Dipercantik) ---
                TextField(
                  controller: lonController,
                  decoration: InputDecoration(
                    labelText: 'Longitude',
                    prefixIcon: const Icon(Icons.gps_fixed),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                  ),
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(color: Colors.red),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
              child: Text(
                'Simpan',
                style: GoogleFonts.poppins(color: Colors.white),
              ),
              onPressed: () {
                final lat = double.tryParse(latController.text) ?? 0.0;
                final lng = double.tryParse(lonController.text) ?? 0.0;

                if (isEditing) {
                  context.read<EventLocationBloc>().add(
                    UpdateLocation(
                      locationId: location.id,
                      name: nameController.text,
                      address: addressController.text,
                      latitude: lat,
                      longitude: lng,
                    ),
                  );
                } else {
                  context.read<EventLocationBloc>().add(
                    AddLocations(
                      name: nameController.text,
                      address: addressController.text,
                      latitude: lat,
                      longitude: lng,
                    ),
                  );
                }
                Navigator.of(dialogContext).pop();
              },
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, EventLocation location) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Hapus'),
        content: Text(
          'Apakah Anda yakin ingin menghapus lokasi "${location.name}"?',
        ),
        actions: [
          TextButton(
            child: const Text('Batal'),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(
              'Hapus',
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            onPressed: () {
              context.read<EventLocationBloc>().add(
                DeleteLocation(locationId: location.id),
              );
              Navigator.of(dialogContext).pop();
            },
          ),
        ],
      ),
    );
  }
}
