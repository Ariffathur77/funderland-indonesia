import 'dart:async';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/bloc/event_management/event_management_bloc.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/screens/content/event/widgets/event_form.dart';
import 'package:intl/intl.dart';

class ManagementEventContent extends StatefulWidget {
  const ManagementEventContent({super.key});

  @override
  State<ManagementEventContent> createState() => _ManagementEventContentState();
}

class _ManagementEventContentState extends State<ManagementEventContent> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _isSearching = false;
  bool _isSearchLoading = false;
  int? _selectedLocationId;
  String? _selectedSortBy;

  @override
  void initState() {
    super.initState();
    context.read<EventManagementBloc>().add(const LoadEvents());
    context.read<CategoryBloc>().add(FetchCategories());
    context.read<EventLocationBloc>().add(FetchLocations());
    context.read<DeviceBloc>().add(FetchDevices());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _applyFilters() {
    final query = _searchController.text.trim();
    // Only search if query is at least 2 characters or empty (to clear search)
    if (query.isEmpty || query.length >= 2) {
      setState(() {
        _isSearchLoading = true;
      });
      context.read<EventManagementBloc>().add(
        LoadEvents(
          query: query.isEmpty ? null : query,
          locationId: _selectedLocationId,
          sortBy: _selectedSortBy,
        ),
      );
    }
  }

  void _showSuccessSnackbar(String title, String message) {
    if (!mounted) return;
    final snackBar = SnackBar(
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      content: AwesomeSnackbarContent(
        title: title,
        message: message,
        contentType: ContentType.success,
      ),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  void _openEventForm(BuildContext context, {EventManagement? event}) async {
    final result = await showDialog<EventManagement>(
      context: context,
      builder: (ctx) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: context.read<CategoryBloc>()),
          BlocProvider.value(value: context.read<EventLocationBloc>()),
          BlocProvider.value(value: context.read<DeviceBloc>()),
        ],
        child: EventForm(event: event),
      ),
    );

    if (result != null && mounted) {
      if (event != null) {
        context.read<EventManagementBloc>().add(
          UpdateEvent(id: event.id, event: result),
        );
        _showSuccessSnackbar('Berhasil!', 'Event telah berhasil diperbarui.');
      } else {
        context.read<EventManagementBloc>().add(CreateEvent(event: result));
        _showSuccessSnackbar(
          'Luar Biasa!',
          'Event baru telah berhasil ditambahkan.',
        );
      }
    }
  }

  void _confirmDelete(BuildContext context, EventManagement event) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Hapus Event"),
        content: Text("Yakin ingin menghapus ${event.name}?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Batal"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              context.read<EventManagementBloc>().add(
                DeleteEvent(id: event.id),
              );
              _showSuccessSnackbar(
                'Berhasil Dihapus!',
                'Event "${event.name}" telah dihapus dari daftar.',
              );
            },
            child: const Text("Hapus"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 720;

        return BlocListener<EventManagementBloc, EventManagementState>(
          listener: (context, state) {
            if (state is EventManagementError) {
              setState(() {
                _isSearchLoading = false;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("❌ Error: ${state.message}")),
              );
            } else if (state is EventManagementLoaded) {
              setState(() {
                _isSearchLoading = false;
              });
            }
          },
          child: Scaffold(
            appBar: isMobile
                ? (_isSearching ? _buildSearchAppBar() : _buildNormalAppBar())
                : null,
            body: RefreshIndicator(
              onRefresh: () async {
                setState(() {
                  _searchController.clear();
                  _selectedLocationId = null;
                  _selectedSortBy = null;
                });
                context.read<EventManagementBloc>().add(const LoadEvents());
              },
              child: Column(
                children: [
                  if (!isMobile) _buildDesktopHeader(context),
                  Expanded(
                    child:
                        BlocBuilder<EventManagementBloc, EventManagementState>(
                          builder: (context, state) {
                            if (state is EventManagementLoaded) {
                              if (state.events.isEmpty) {
                                return const Center(
                                  child: Text("Tidak ada event ditemukan."),
                                );
                              }
                              return SingleChildScrollView(
                                child: Padding(
                                  padding: const EdgeInsets.all(24.0),
                                  child: Wrap(
                                    spacing: 24,
                                    runSpacing: 24,
                                    children: state.events.map((event) {
                                      return _EventCard(
                                        event: event,
                                        onEdit: () => _openEventForm(
                                          context,
                                          event: event,
                                        ),
                                        onDelete: () =>
                                            _confirmDelete(context, event),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              );
                            }
                            if (state is EventManagementError) {
                              return Center(
                                child: Text(
                                  "Gagal memuat data: ${state.message}",
                                ),
                              );
                            }
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          },
                        ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  AppBar _buildNormalAppBar() {
    return AppBar(
      title: const Text("Manajemen Event"),
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 1,
      actions: [
        IconButton(
          tooltip: "Tambah Event",
          icon: const Icon(Icons.add_circle_outline),
          onPressed: () => _openEventForm(context),
        ),
        IconButton(
          tooltip: "Cari Event",
          icon: const Icon(Icons.search),
          onPressed: () {
            setState(() {
              _isSearching = true;
            });
          },
        ),
      ],
    );
  }

  AppBar _buildSearchAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 1,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () {
          setState(() {
            _isSearching = false;
            _searchController.clear();
          });
          context.read<EventManagementBloc>().add(const LoadEvents());
        },
      ),
      title: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: "Cari event...",
                border: InputBorder.none,
              ),
              onChanged: (query) {
                if (_debounce?.isActive ?? false) _debounce!.cancel();
                _debounce = Timer(const Duration(milliseconds: 500), () {
                  final trimmedQuery = query.trim();
                  // Only search if query is at least 2 characters or empty
                  if (trimmedQuery.isEmpty || trimmedQuery.length >= 2) {
                    setState(() {
                      _isSearchLoading = true;
                    });
                    context.read<EventManagementBloc>().add(
                      LoadEvents(
                        query: trimmedQuery.isEmpty ? null : trimmedQuery,
                      ),
                    );
                  }
                });
              },
            ),
          ),
          if (_isSearchLoading)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          SizedBox(
            width: 200,
            child: DropdownButtonFormField<String>(
              initialValue: _selectedSortBy,
              hint: const Text("Urutkan Harga"),
              items: const [
                DropdownMenuItem(
                  value: 'price_desc',
                  child: Text("Tinggi ke Rendah"),
                ),
                DropdownMenuItem(
                  value: 'price_asc',
                  child: Text("Rendah ke Tinggi"),
                ),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedSortBy = value;
                });
                _applyFilters();
              },
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
          const SizedBox(width: 16),
          BlocBuilder<EventLocationBloc, EventLocationState>(
            builder: (context, state) {
              if (state is LocationLoaded) {
                return SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<int>(
                    initialValue: _selectedLocationId,
                    hint: const Text("Filter Lokasi"),
                    items: [
                      const DropdownMenuItem<int>(
                        value: null,
                        child: Text("Semua Lokasi"),
                      ),
                      ...state.locations.map((loc) {
                        return DropdownMenuItem(
                          value: loc.id,
                          child: Text(loc.name),
                        );
                      }),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedLocationId = value;
                      });
                      _applyFilters();
                    },
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                    ),
                  ),
                );
              }
              return const SizedBox(
                width: 200,
                child: Text("Memuat lokasi..."),
              );
            },
          ),
          const SizedBox(width: 16),
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: "Cari event...",
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: _isSearchLoading
                    ? Container(
                        width: 20,
                        height: 20,
                        padding: const EdgeInsets.all(2),
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          if (_searchController.text.isNotEmpty) {
                            _searchController.clear();
                            _applyFilters();
                          }
                        },
                      ),
              ),
              onChanged: (query) {
                if (_debounce?.isActive ?? false) _debounce!.cancel();
                _debounce = Timer(const Duration(milliseconds: 500), () {
                  _applyFilters();
                });
              },
            ),
          ),
          const SizedBox(width: 16),
          ElevatedButton.icon(
            onPressed: () => _openEventForm(context),
            icon: const Icon(Icons.add),
            label: const Text("Tambah Event"),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              backgroundColor: Theme.of(context).primaryColor,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final EventManagement event;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EventCard({
    required this.event,
    required this.onEdit,
    required this.onDelete,
  });

  String _formatDate(DateTime date) {
    return DateFormat('d MMM yyyy', 'id_ID').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = event.bannerImage;

    return SizedBox(
      width: 320,
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 5,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                if (imageUrl != null && imageUrl.isNotEmpty)
                  Image.network(
                    imageUrl,
                    height: 180,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        _buildImagePlaceholder(),
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        height: 180,
                        color: Colors.grey.shade200,
                        child: const Center(child: CircularProgressIndicator()),
                      );
                    },
                  )
                else
                  _buildImagePlaceholder(),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildInfoRow(context, "Location:", event.location.name),
                  _buildInfoRow(
                    context,
                    "Start Date:",
                    _formatDate(event.startDate),
                  ),
                  _buildInfoRow(
                    context,
                    "End Date:",
                    _formatDate(event.endDate),
                  ),
                  _buildInfoRow(context, "Category:", event.category.name),
                  _buildInfoRow(
                    context,
                    "Pendamping:",
                    event.freeCompanion ? "Gratis" : "Tidak Dibutuhkan",
                  ),
                  const SizedBox(height: 16),
                  Text(
                    NumberFormat.currency(
                      locale: 'id_ID',
                      symbol: 'Rp ',
                      decimalDigits: 0,
                    ).format(event.ticketPrice),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 4.0,
              ),
              child: Column(
                children: [
                  _buildActionButton(
                    context,
                    "Edit Event",
                    Colors.orange,
                    onEdit,
                  ),
                  _buildActionButton(
                    context,
                    "Delete Event",
                    Colors.red.shade700,
                    onDelete,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePlaceholder() {
    return Container(
      height: 180,
      width: double.infinity,
      color: Colors.grey.shade300,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey,
        size: 48,
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    String text,
    Color color,
    VoidCallback onPressed,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            elevation: 2,
          ),
          child: Text(text, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
