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
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:intl/intl.dart';

class ManagementEventContent extends StatefulWidget {
  const ManagementEventContent({super.key});

  @override
  State<ManagementEventContent> createState() => _ManagementEventContentState();
}

class _ManagementEventContentState extends State<ManagementEventContent>
    with TickerProviderStateMixin {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _isSearching = false;
  bool _isSearchLoading = false;
  int? _selectedLocationId;
  String? _selectedSortBy;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    print("ManagementEventContent: initState called");
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));
    print("ManagementEventContent: Dispatching LoadEvents");
    context.read<EventManagementBloc>().add(const LoadEvents());
    context.read<CategoryBloc>().add(FetchCategories());
    context.read<EventLocationBloc>().add(FetchLocations());
    context.read<DeviceBloc>().add(FetchDevices());
  }

  @override
  void dispose() {
    _fadeController.dispose();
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
        // ignore: use_build_context_synchronously
        context.read<EventManagementBloc>().add(
          UpdateEvent(id: event.id, event: result),
        );
        _showSuccessSnackbar('Berhasil!', 'Event telah berhasil diperbarui.');
      } else {
        // ignore: use_build_context_synchronously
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
    print("ManagementEventContent: Building widget");
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 720;
        print("ManagementEventContent: isMobile = $isMobile");

        return BlocListener<EventManagementBloc, EventManagementState>(
          listener: (context, state) {
            print(
              "ManagementEventContent: BlocListener received state = $state",
            );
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
              _fadeController.forward();
            }
          },
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.orange.shade50,
                  Colors.white,
                  Colors.blue.shade50,
                ],
              ),
            ),
            child: Scaffold(
              backgroundColor: Colors.transparent,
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
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child:
                            BlocBuilder<
                              EventManagementBloc,
                              EventManagementState
                            >(
                              builder: (context, state) {
                                if (state is EventManagementLoaded) {
                                  if (state.events.isEmpty) {
                                    return _buildEmptyState();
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
                                  return _buildErrorState(state.message);
                                }
                                return _buildLoadingState();
                              },
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  AppBar _buildNormalAppBar() {
    return AppBar(
      title: Text(
        "Manajemen Event",
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
      ),
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      flexibleSpace: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
      actions: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.orange.shade400, Colors.orange.shade600],
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            tooltip: "Tambah Event",
            icon: const Icon(Icons.add, color: Colors.white, size: 20),
            onPressed: () => _openEventForm(context),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.blue.shade400, Colors.blue.shade600],
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            tooltip: "Cari Event",
            icon: const Icon(Icons.search, color: Colors.white, size: 20),
            onPressed: () {
              setState(() {
                _isSearching = true;
              });
            },
          ),
        ),
      ],
    );
  }

  AppBar _buildSearchAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 1,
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
      actions: [
        IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            setState(() {
              _isSearching = false;
              _searchController.clear();
            });
            context.read<EventManagementBloc>().add(const LoadEvents());
          },
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 720;
        debugPrint(
          'EventManagementContent: isMobile = $isMobile, width = ${constraints.maxWidth}',
        );

        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Wrap(
              spacing: 24,
              runSpacing: 24,
              children: List.generate(
                isMobile ? 4 : 6,
                (index) => ShimmerWidgets.eventCardShimmer(isMobile: isMobile),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(48),
        margin: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              // ignore: deprecated_member_use
              color: Colors.grey.withOpacity(0.1),
              spreadRadius: 4,
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.grey.shade400, Colors.grey.shade600],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(
                Icons.event_busy,
                color: Colors.white,
                size: 40,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Belum Ada Event',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tambahkan event pertama Anda untuk memulai',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade400, Colors.orange.shade600],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    // ignore: deprecated_member_use
                    color: Colors.orange.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: () => _openEventForm(context),
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text('Tambah Event Pertama'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
        margin: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              // ignore: deprecated_member_use
              color: Colors.red.withOpacity(0.1),
              spreadRadius: 4,
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.red.shade400, Colors.red.shade600],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(
                Icons.error_outline,
                color: Colors.white,
                size: 40,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Terjadi Kesalahan',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade400, Colors.orange.shade600],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    // ignore: deprecated_member_use
                    color: Colors.orange.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: () {
                  context.read<EventManagementBloc>().add(const LoadEvents());
                },
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text('Coba Lagi'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isVeryWide = constraints.maxWidth > 1200;
          return Column(
            children: [
              // First row: Sort and Location filters
              Row(
                children: [
                  Flexible(
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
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
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: BlocBuilder<EventLocationBloc, EventLocationState>(
                      builder: (context, state) {
                        if (state is LocationLoaded) {
                          return DropdownButtonFormField<int>(
                            isExpanded: true,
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
                          );
                        }
                        return const Text("Memuat lokasi...");
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Second row: Search and Add button
              Row(
                children: [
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
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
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
                        _debounce = Timer(
                          const Duration(milliseconds: 500),
                          () {
                            _applyFilters();
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    onPressed: () => _openEventForm(context),
                    icon: const Icon(Icons.add),
                    label: const Text("Tambah Event"),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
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

  bool _isExpired(EventManagement event) {
    final now = DateTime.now();

    // dianggap expired setelah melewati endDate (hingga 23:59:59 hari itu)
    final endOfDay = DateTime(
      event.endDate.year,
      event.endDate.month,
      event.endDate.day,
      23,
      59,
      59,
    );

    return endOfDay.isBefore(now);
  }

  String _getDisplayPrice(EventManagement event) {
    final now = DateTime.now();

    final start = DateTime(
      event.startDate.year,
      event.startDate.month,
      event.startDate.day,
    );
    final end = DateTime(
      event.endDate.year,
      event.endDate.month,
      event.endDate.day,
      23,
      59,
      59,
    );

    final isActiveToday =
        now.isAfter(start.subtract(const Duration(seconds: 1))) &&
        now.isBefore(end);
    final isWeekendToday =
        now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;

    final priceToShow = (isActiveToday && isWeekendToday)
        ? event.weekendPrice
        : event.ticketPrice;

    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(priceToShow);
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = event.bannerImage;
    final isExpired = _isExpired(event);

    final titleColor = isExpired ? Colors.grey.shade600 : Colors.grey.shade800;
    final valueColor = isExpired ? Colors.grey.shade600 : Colors.grey.shade800;
    final labelColor = Colors.grey.shade600;

    return Container(
      width: 320,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isExpired
              ? [Colors.grey.shade200, Colors.grey.shade100]
              : [Colors.white, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: (isExpired ? Colors.black : Colors.grey).withOpacity(0.15),
            spreadRadius: 2,
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image Section with Gradient Overlay
            Stack(
              children: [
                if (imageUrl != null && imageUrl.isNotEmpty)
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: isExpired
                        ? ColorFiltered(
                            colorFilter: const ColorFilter.matrix(<double>[
                              0.2126, 0.7152, 0.0722, 0, 0, // grayscale
                              0.2126, 0.7152, 0.0722, 0, 0,
                              0.2126, 0.7152, 0.0722, 0, 0,
                              0, 0, 0, 1, 0,
                            ]),
                            child: Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  _buildImagePlaceholder(isExpired: isExpired),
                              loadingBuilder:
                                  (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return Container(
                                      color: Colors.grey.shade200,
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    );
                                  },
                            ),
                          )
                        : Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildImagePlaceholder(isExpired: isExpired),
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                color: Colors.grey.shade200,
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.orange,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  )
                else
                  _buildImagePlaceholder(isExpired: isExpired),

                // Gradient overlay
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          // ignore: deprecated_member_use
                          Colors.black.withOpacity(0.7),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ),

                // Price badge
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isExpired
                            ? [Colors.grey.shade500, Colors.grey.shade700]
                            : [Colors.orange.shade400, Colors.orange.shade600],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          // ignore: deprecated_member_use
                          color: (isExpired ? Colors.black : Colors.orange)
                              .withOpacity(0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      _getDisplayPrice(event),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),

                // Optional: Badge "Berakhir" kalau expired
                if (isExpired)
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        "Berakhir",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Content Section
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Event Name
                  Text(
                    event.name,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 16),

                  // Lokasi
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          // ignore: deprecated_member_use
                          color: Colors.blue.shade600.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.location_on_outlined,
                          color: isExpired
                              ? Colors.grey.shade600
                              : Colors.blue.shade600,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Lokasi",
                              style: TextStyle(
                                fontSize: 12,
                                color: labelColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              event.location.name,
                              style: TextStyle(
                                fontSize: 14,
                                color: valueColor,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Tanggal
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          // ignore: deprecated_member_use
                          color: Colors.green.shade600.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.calendar_today_outlined,
                          color: isExpired
                              ? Colors.grey.shade600
                              : Colors.green.shade600,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Tanggal",
                              style: TextStyle(
                                fontSize: 12,
                                color: labelColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "${_formatDate(event.startDate)} - ${_formatDate(event.endDate)}",
                              style: TextStyle(
                                fontSize: 14,
                                color: valueColor,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Kategori
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          // ignore: deprecated_member_use
                          color: Colors.purple.shade600.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.category_outlined,
                          color: isExpired
                              ? Colors.grey.shade600
                              : Colors.purple.shade600,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Kategori",
                              style: TextStyle(
                                fontSize: 12,
                                color: labelColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              event.category.name,
                              style: TextStyle(
                                fontSize: 14,
                                color: valueColor,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Pendamping
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color:
                              (event.freeCompanion
                                      ? Colors.green.shade600
                                      : Colors.grey.shade600)
                                  // ignore: deprecated_member_use
                                  .withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.people_outline,
                          color: isExpired
                              ? Colors.grey.shade600
                              : (event.freeCompanion
                                    ? Colors.green.shade600
                                    : Colors.grey.shade600),
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Pendamping",
                              style: TextStyle(
                                fontSize: 12,
                                color: labelColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              event.freeCompanion
                                  ? "Gratis"
                                  : "Tidak Dibutuhkan",
                              style: TextStyle(
                                fontSize: 14,
                                color: valueColor,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Action Buttons
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isExpired ? Colors.grey.shade200 : Colors.grey.shade50,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isExpired
                              ? [Colors.grey.shade500, Colors.grey.shade700]
                              : [
                                  Colors.orange.shade400,
                                  Colors.orange.shade600,
                                ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            // ignore: deprecated_member_use
                            color: (isExpired ? Colors.black : Colors.orange)
                                .withOpacity(0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton.icon(
                        // Kalau mau expired tidak bisa di-edit: ganti jadi (isExpired ? null : onEdit)
                        onPressed: onEdit,
                        icon: const Icon(
                          Icons.edit,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: const Text(
                          'Edit',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isExpired
                              ? [Colors.grey.shade600, Colors.grey.shade800]
                              : [Colors.red.shade400, Colors.red.shade600],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            // ignore: deprecated_member_use
                            color: (isExpired ? Colors.black : Colors.red)
                                .withOpacity(0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton.icon(
                        // Kalau mau expired tidak bisa dihapus: ganti jadi (isExpired ? null : onDelete)
                        onPressed: onDelete,
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: const Text(
                          'Hapus',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePlaceholder({required bool isExpired}) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: isExpired ? Colors.grey.shade300 : Colors.grey.shade300,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: isExpired ? Colors.grey.shade600 : Colors.grey,
          size: 48,
        ),
      ),
    );
  }
}
