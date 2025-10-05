import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

// Widget utama untuk Lokasi Event
class LokasiEventContent extends StatefulWidget {
  const LokasiEventContent({super.key});

  @override
  State<LokasiEventContent> createState() => _LokasiEventContentState();
}

class _LokasiEventContentState extends State<LokasiEventContent> {
  List<EventLocation> _locations = [];
  bool _isLoading = true;
  String? _error;
  late EventLocationRepository _repository;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository = context.read<EventLocationRepository>();
    if (_locations.isEmpty) {
      _loadLocations();
    }
  }

  Future<void> _loadLocations() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final locations = await _repository.getEventLocations();
      setState(() {
        _locations = locations;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _addLocation(
    String name,
    String address,
    double latitude,
    double longitude,
  ) async {
    try {
      await _repository.createEventLocation(
        name: name,
        address: address,
        latitude: latitude,
        longitude: longitude,
      );
      _showSuccessSnackBar('Lokasi berhasil ditambahkan!');
      _loadLocations();
    } catch (e) {
      _showErrorSnackBar('Gagal menambah lokasi: ${e.toString()}');
    }
  }

  Future<void> _updateLocation(
    int id,
    String name,
    String address,
    double latitude,
    double longitude,
  ) async {
    try {
      await _repository.updateEventLocation(
        locationId: id,
        name: name,
        address: address,
        latitude: latitude,
        longitude: longitude,
      );
      _showSuccessSnackBar('Lokasi berhasil diperbarui!');
      _loadLocations();
    } catch (e) {
      _showErrorSnackBar('Gagal memperbarui lokasi: ${e.toString()}');
    }
  }

  Future<void> _deleteLocation(int id) async {
    try {
      await _repository.deleteEventLocation(id);
      _showSuccessSnackBar('Lokasi berhasil dihapus!');
      _loadLocations();
    } catch (e) {
      _showErrorSnackBar('Gagal menghapus lokasi: ${e.toString()}');
    }
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(child: Text('Error: $_error'));
    }

    return _buildMainLayout(context, _locations);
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
    final buttonStyle = ElevatedButton.styleFrom(
      backgroundColor: Colors.orange,
      foregroundColor: Colors.white,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          "Lokasi Event",
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        if (isMobile)
          ElevatedButton(
            onPressed: () => _showAddOrEditLocationDialog(context),
            style: buttonStyle.copyWith(
              shape: const WidgetStatePropertyAll(CircleBorder()),
              padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
            ),
            child: const Icon(Icons.add, size: 24),
          )
        else
          ElevatedButton.icon(
            onPressed: () => _showAddOrEditLocationDialog(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text("Tambah Lokasi"),
            style: buttonStyle.copyWith(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
            headingRowColor: WidgetStatePropertyAll(Colors.grey.shade100),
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
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
    );
    if (!await launchUrl(googleMapsUrl)) {
      throw Exception('Tidak bisa membuka peta');
    }
  }

  void _showAddOrEditLocationDialog(
    BuildContext context, {
    EventLocation? location,
  }) {
    final bool isEditing = location != null;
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
            borderRadius: BorderRadius.circular(16.0),
          ),
          title: Text(
            isEditing ? 'Edit Lokasi' : 'Tambah Lokasi Baru',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 18,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Nama Lokasi',
                    prefixIcon: const Icon(Icons.location_city),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: addressController,
                  decoration: InputDecoration(
                    labelText: 'Alamat Lengkap',
                    prefixIcon: const Icon(Icons.location_on_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: latController,
                  decoration: InputDecoration(
                    labelText: 'Latitude',
                    prefixIcon: const Icon(Icons.explore_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: lonController,
                  decoration: InputDecoration(
                    labelText: 'Longitude',
                    prefixIcon: const Icon(Icons.gps_fixed),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          actions: [
            TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: const Text('Simpan'),
              onPressed: () {
                if (nameController.text.isNotEmpty &&
                    addressController.text.isNotEmpty &&
                    latController.text.isNotEmpty &&
                    lonController.text.isNotEmpty) {
                  final lat = double.tryParse(latController.text) ?? 0.0;
                  final lng = double.tryParse(lonController.text) ?? 0.0;

                  if (isEditing) {
                    _updateLocation(
                      location.id,
                      nameController.text,
                      addressController.text,
                      lat,
                      lng,
                    );
                  } else {
                    _addLocation(
                      nameController.text,
                      addressController.text,
                      lat,
                      lng,
                    );
                  }
                  Navigator.of(dialogContext).pop();
                }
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
              _deleteLocation(location.id);
              Navigator.of(dialogContext).pop();
            },
          ),
        ],
      ),
    );
  }
}
