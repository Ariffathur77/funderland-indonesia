// lib/screens/content/event/management_event_content.dart
// FULL CODE — ManagementEventContent + EventCard (promo + banner cache bust + filters)
// Catatan: butuh EventFormResult & EventForm dari event_form.dart

import 'dart:async';

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/bloc/event_management/event_management_bloc.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/screens/content/event/widgets/event_form.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:intl/intl.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:typed_data';
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:universal_html/html.dart' as html; // untuk web download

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

  int? _selectedLocationId; // null = semua lokasi
  String? _selectedSortBy; // null = default (backend)

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  int _listCacheBust = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

    context.read<EventManagementBloc>().add(const LoadEvents());
    context.read<CategoryBloc>().add(FetchCategories());
    context.read<EventLocationBloc>().add(FetchLocations());
    context.read<DeviceBloc>().add(FetchDevices());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _fadeController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  EdgeInsets _pagePadding(AppSizes sizes, bool isMobile) {
    if (isMobile) return EdgeInsets.all(sizes.hPadding);
    return const EdgeInsets.symmetric(horizontal: 12, vertical: 12);
  }

  Widget _desktopWidthWrap({required bool isMobile, required Widget child}) {
    if (isMobile) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: FractionallySizedBox(widthFactor: 0.985, child: child),
    );
  }

  void _applyFilters({bool fromUserAction = true}) {
    final query = _searchController.text.trim();
    if (query.isNotEmpty && query.length < 2) return;

    if (mounted) {
      setState(() {
        _isSearchLoading = true;
        _listCacheBust = DateTime.now().millisecondsSinceEpoch;
      });
      if (fromUserAction) _fadeController.reset();
    }

    context.read<EventManagementBloc>().add(
      LoadEvents(
        query: query.isEmpty ? null : query,
        locationId: _selectedLocationId,
        sortBy: _selectedSortBy,
      ),
    );
  }

  void _debouncedApply() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      _applyFilters(fromUserAction: true);
    });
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

  Future<void> _openEventForm(
    BuildContext context, {
    EventManagement? event,
  }) async {
    final bloc = context.read<EventManagementBloc>();

    final res = await showDialog<EventFormResult?>(
      context: context,
      builder: (ctx) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: context.read<CategoryBloc>()),
          BlocProvider.value(value: context.read<EventLocationBloc>()),
          BlocProvider.value(value: context.read<DeviceBloc>()),
        ],
        child: EventForm(
          event: event,
          onSubmit: (formResult) async {
            final eventToSubmit = formResult.event;

            // Dengarkan state berikutnya dari bloc SEBELUM dispatch,
            // supaya tidak ada race condition.
            final futureState = bloc.stream.firstWhere(
              (s) => s is EventManagementLoaded || s is EventManagementError,
            );

            if (event != null) {
              bloc.add(UpdateEvent(id: event.id, event: eventToSubmit));
            } else {
              bloc.add(CreateEvent(event: eventToSubmit));
            }

            final nextState = await futureState.timeout(
              const Duration(seconds: 20),
              onTimeout: () => EventManagementError(message: 'Waktu tunggu habis'),
            );

            if (nextState is EventManagementError) {
              return false;
            }
            return true;
          },
        ),
      ),
    );

    if (!mounted || res == null) return;

    // Form sudah pop sendiri lewat tombol Batal setelah sukses.
    // Snackbar sukses sudah ditampilkan oleh EventForm; tapi kalau
    // kamu tetap mau snackbar khas awesome_snackbar_content di sini, bisa panggil:
    if (event != null) {
      _showSuccessSnackbar('Berhasil!', 'Event telah berhasil diperbarui.');
    } else {
      _showSuccessSnackbar(
        'Luar Biasa!',
        'Event baru telah berhasil ditambahkan.',
      );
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

  Future<void> _refresh() async {
    if (!mounted) return;

    setState(() {
      _isSearching = false;
      _isSearchLoading = false;
      _searchController.clear();
      _selectedLocationId = null;
      _selectedSortBy = null;
      _listCacheBust = DateTime.now().millisecondsSinceEpoch;
    });

    _fadeController.reset();
    context.read<EventManagementBloc>().add(const LoadEvents());
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);
    final isMobile =
        device == DeviceSize.mobile || device == DeviceSize.mobileSmall;

    return BlocListener<EventManagementBloc, EventManagementState>(
      listener: (context, state) {
        if (!mounted) return;

        if (state is EventManagementError) {
          setState(() => _isSearchLoading = false);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text("❌ Error: ${state.message}")));
        } else if (state is EventManagementLoaded) {
          setState(() => _isSearchLoading = false);
          if (!_fadeController.isCompleted) _fadeController.forward();
        }
      },
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.orange.shade50, Colors.white, Colors.blue.shade50],
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: isMobile
              ? (_isSearching
                    ? _buildSearchAppBar(sizes)
                    : _buildNormalAppBar(sizes))
              : null,
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: Column(
              children: [
                if (!isMobile) _buildDesktopHeader(context, sizes, isMobile),
                Expanded(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: BlocBuilder<EventManagementBloc, EventManagementState>(
                      builder: (context, state) {
                        if (state is EventManagementLoaded) {
                          if (state.events.isEmpty) {
                            return _buildEmptyState(sizes, isMobile);
                          }

                          if (isMobile) {
                            return ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: _pagePadding(sizes, true),
                              itemCount: state.events.length,
                              separatorBuilder: (_, __) =>
                                  SizedBox(height: sizes.gapMd),
                              itemBuilder: (context, index) {
                                final event = state.events[index];
                                return _EventCard(
                                  event: event,
                                  listCacheBust: _listCacheBust,
                                  onEdit: () =>
                                      _openEventForm(context, event: event),
                                  onDelete: () =>
                                      _confirmDelete(context, event),
                                  apiClient: context.read<ApiClient>(),
                                );
                              },
                            );
                          }

                          final gridPad = _pagePadding(sizes, false);

                          return _desktopWidthWrap(
                            isMobile: false,
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final maxCrossAxisExtent =
                                    (device == DeviceSize.desktop)
                                    ? 460.0
                                    : 440.0;

                                final mainAxisExtent = 620.0;

                                return GridView.builder(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: gridPad,
                                  gridDelegate:
                                      SliverGridDelegateWithMaxCrossAxisExtent(
                                        maxCrossAxisExtent: maxCrossAxisExtent,
                                        mainAxisExtent: mainAxisExtent,
                                        crossAxisSpacing: sizes.gapLg,
                                        mainAxisSpacing: sizes.gapLg,
                                      ),
                                  itemCount: state.events.length,
                                  itemBuilder: (context, index) {
                                    final event = state.events[index];
                                    return _EventCard(
                                      event: event,
                                      listCacheBust: _listCacheBust,
                                      onEdit: () =>
                                          _openEventForm(context, event: event),
                                      onDelete: () =>
                                          _confirmDelete(context, event),
                                      apiClient: context.read<ApiClient>(),
                                    );
                                  },
                                );
                              },
                            ),
                          );
                        }

                        if (state is EventManagementError) {
                          return _buildErrorState(
                            state.message,
                            sizes,
                            isMobile,
                          );
                        }

                        return _buildLoadingState(sizes, isMobile);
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
  }

  AppBar _buildNormalAppBar(AppSizes sizes) {
    return AppBar(
      title: Text(
        "Manajemen Event",
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: sizes.h3),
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
            onPressed: () => setState(() => _isSearching = true),
          ),
        ),
      ],
    );
  }

  AppBar _buildSearchAppBar(AppSizes sizes) {
    return AppBar(
      automaticallyImplyLeading: false,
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
              onChanged: (_) => _debouncedApply(),
            ),
          ),
          if (_isSearchLoading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.orange),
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
              _isSearchLoading = false;
              _searchController.clear();
              _listCacheBust = DateTime.now().millisecondsSinceEpoch;
            });
            _fadeController.reset();
            context.read<EventManagementBloc>().add(
              LoadEvents(
                query: null,
                locationId: _selectedLocationId,
                sortBy: _selectedSortBy,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildLoadingState(AppSizes sizes, bool isMobile) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: _desktopWidthWrap(
        isMobile: isMobile,
        child: Padding(
          padding: _pagePadding(sizes, isMobile),
          child: Wrap(
            spacing: sizes.gapLg,
            runSpacing: sizes.gapLg,
            children: List.generate(
              isMobile ? 4 : 6,
              (index) => ShimmerWidgets.eventCardShimmer(isMobile: isMobile),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(AppSizes sizes, bool isMobile) {
    return _desktopWidthWrap(
      isMobile: isMobile,
      child: Center(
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
                  fontSize: sizes.h3,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tambahkan event pertama Anda untuk memulai',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: sizes.body,
                  color: Colors.grey.shade600,
                ),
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
                    padding: sizes.buttonPadding,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(String message, AppSizes sizes, bool isMobile) {
    return _desktopWidthWrap(
      isMobile: isMobile,
      child: Center(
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
                  fontSize: sizes.h3,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: sizes.body,
                  color: Colors.grey.shade600,
                ),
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
                      color: Colors.orange.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: () {
                    _fadeController.reset();
                    _applyFilters(fromUserAction: false);
                  },
                  icon: const Icon(Icons.refresh, color: Colors.white),
                  label: const Text('Coba Lagi'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    padding: sizes.buttonPadding,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopHeader(
    BuildContext context,
    AppSizes sizes,
    bool isMobile,
  ) {
    return _desktopWidthWrap(
      isMobile: isMobile,
      child: Padding(
        padding: _pagePadding(sizes, false),
        child: Column(
          children: [
            Row(
              children: [
                Flexible(
                  child: DropdownButtonFormField<String?>(
                    isExpanded: true,
                    value: _selectedSortBy,
                    hint: const Text("Urutkan Harga"),
                    items: const [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text("Default"),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'price_desc',
                        child: Text("Tinggi ke Rendah"),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'price_asc',
                        child: Text("Rendah ke Tinggi"),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedSortBy = value);
                      _applyFilters(fromUserAction: true);
                    },
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: BlocBuilder<EventLocationBloc, EventLocationState>(
                    builder: (context, state) {
                      if (state is LocationLoaded) {
                        return DropdownButtonFormField<int?>(
                          isExpanded: true,
                          value: _selectedLocationId,
                          hint: const Text("Filter Lokasi"),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text("Semua Lokasi"),
                            ),
                            ...state.locations.map((loc) {
                              return DropdownMenuItem<int?>(
                                value: loc.id,
                                child: Text(loc.name),
                              );
                            }),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedLocationId = value);
                            _applyFilters(fromUserAction: true);
                          },
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                        );
                      }
                      return const Align(
                        alignment: Alignment.centerLeft,
                        child: Text("Memuat lokasi..."),
                      );
                    },
                  ),
                ),
              ],
            ),
            SizedBox(height: sizes.gapMd),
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
                              padding: const EdgeInsets.all(10),
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                if (_searchController.text.isNotEmpty) {
                                  _searchController.clear();
                                  _applyFilters(fromUserAction: true);
                                }
                              },
                            ),
                    ),
                    onChanged: (_) => _debouncedApply(),
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: () => _openEventForm(context),
                  icon: const Icon(Icons.add),
                  label: const Text("Tambah Event"),
                  style: ElevatedButton.styleFrom(
                    padding: sizes.buttonPadding,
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
        ),
      ),
    );
  }
}

enum _EventStatus { upcoming, ongoing, expired }

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

_EventStatus _getEventStatus(EventManagement event) {
  final today = _dateOnly(DateTime.now());
  final start = _dateOnly(event.startDate);
  final end = _dateOnly(event.endDate);

  if (end.isBefore(today)) return _EventStatus.expired;
  if (start.isAfter(today)) return _EventStatus.upcoming;
  return _EventStatus.ongoing;
}

class _EventCard extends StatelessWidget {
  final EventManagement event;
  final int listCacheBust; // refresh key from parent
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ApiClient apiClient;

  const _EventCard({
    required this.event,
    required this.listCacheBust,
    required this.onEdit,
    required this.onDelete,
    required this.apiClient,
  });

  Future<void> _showQrDialog(BuildContext context) async {
    // Tampilkan loading dialog dulu
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: SizedBox(
          height: 80,
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
    );

    try {
      // Fetch QR dari backend
      final response = await apiClient.getBytes('/events/${event.id}/qr');

      if (!context.mounted) return;
      Navigator.of(context).pop(); // tutup loading

      final bookingLink =
          'https://funderlandindonesia.com/booking?event_id=${event.id}';

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(Icons.qr_code_2, color: Colors.orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'QR Booking — ${event.name}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Gambar QR
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    response,
                    width: 240,
                    height: 240,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 14),
                // Link info
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.link, size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          bookingLink,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.blue,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Customer scan QR ini untuk booking langsung.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          actions: [
            // Tombol Download/Share
            TextButton.icon(
              onPressed: () => _downloadOrShareQr(context, response),
              icon: const Icon(Icons.download),
              label: const Text('Simpan'),
              style: TextButton.styleFrom(foregroundColor: Colors.blue),
            ),
            TextButton.icon(
              onPressed: () => _shareQr(context, response, bookingLink),
              icon: const Icon(Icons.share),
              label: const Text('Share'),
              style: TextButton.styleFrom(foregroundColor: Colors.green),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context).pop(); // tutup loading
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal load QR: $e')));
    }
  }

  Future<void> _downloadOrShareQr(BuildContext context, Uint8List bytes) async {
    final safeName = event.name
        .replaceAll(RegExp(r'[^\w\s-]'), '_')
        .trim()
        .replaceAll(' ', '_');

    if (kIsWeb) {
      // Web: trigger download via browser
      final base64Data = base64Encode(bytes);
      final anchor =
          html.AnchorElement(href: 'data:image/png;base64,$base64Data')
            ..setAttribute('download', 'qr_$safeName.png')
            ..click();
    } else {
      // Mobile/Desktop: simpan ke temp lalu share
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/qr_$safeName.png');
      await file.writeAsBytes(bytes);
      if (!context.mounted) return;
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/png'),
      ], text: 'QR Booking ${event.name}');
    }
  }

  Future<void> _shareQr(
    BuildContext context,
    Uint8List bytes,
    String link,
  ) async {
    final safeName = event.name
        .replaceAll(RegExp(r'[^\w\s-]'), '_')
        .trim()
        .replaceAll(' ', '_');

    if (kIsWeb) {
      // ✅ Copy link ke clipboard
      await Clipboard.setData(ClipboardData(text: link));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Link disalin: $link',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          backgroundColor: Colors.green.shade700,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {},
          ),
        ),
      );
      return;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/qr_$safeName.png');
    await file.writeAsBytes(bytes);
    if (!context.mounted) return;
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'image/png')],
      text: '🎟️ Booking ${event.name}\n$link',
      subject: 'QR Booking ${event.name}',
    );
  }

  String _formatDate(DateTime date) =>
      DateFormat('d MMM yyyy', 'id_ID').format(date);

  String _appendCacheBust(String url, int ts) {
    final u = url.trim();
    if (u.isEmpty) return u;
    final sep = u.contains('?') ? '&' : '?';
    return '$u${sep}cb=$ts';
  }

  String _getDisplayPrice(EventManagement event) {
    final fmt = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // ✅ Cek price_schedule aktif duluan
    if (event.priceSchedules != null && event.priceSchedules!.isNotEmpty) {
      final activeSchedule = event.priceSchedules.firstWhereOrNull(
        (s) =>
            s.isActive &&
            !today.isBefore(s.startDate) &&
            !today.isAfter(s.endDate),
      );
      if (activeSchedule != null) {
        // semua hari = premium, pakai weekendPrice dari schedule
        return '${fmt.format(activeSchedule.weekendPrice)} ✦';
      }
    }

    // fallback: promo / normal
    final isWeekend =
        now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;
    final normalPrice = event.ticketPrice ?? 0;
    final weekendPrice = event.weekendPrice;
    final basePrice = (isWeekend && weekendPrice != null && weekendPrice > 0)
        ? weekendPrice
        : normalPrice;

    final isPromoActive =
        event.promoEnabled &&
        event.promoStartDate != null &&
        event.promoEndDate != null &&
        () {
          final d = DateTime(now.year, now.month, now.day);
          final start = event.promoStartDate!.toLocal();
          final end = event.promoEndDate!.toLocal();
          final startDay = DateTime(start.year, start.month, start.day);
          final endDay = DateTime(end.year, end.month, end.day);
          return !d.isBefore(startDay) && !d.isAfter(endDay);
        }();

    if (isPromoActive) {
      final promoFinal = (isWeekend && (event.promoWeekendPrice ?? 0) > 0)
          ? event.promoWeekendPrice
          : event.promoPrice;
      if (promoFinal != null) return fmt.format(promoFinal);
    }

    return fmt.format(basePrice);
  }

  Widget _buildImagePlaceholder(bool expired) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.grey.shade300,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: expired ? Colors.grey.shade600 : Colors.grey,
          size: 48,
        ),
      ),
    );
  }

  Widget? _buildPromoPriceRow({
    required EventManagement event,
    required bool isWeekend,
  }) {
    final promoPrice = isWeekend ? event.promoWeekendPrice : event.promoPrice;
    if (promoPrice == null || promoPrice <= 0) return null;

    return _infoRow(
      icon: isWeekend ? Icons.weekend : Icons.sell,
      iconBg: Colors.red.shade100,
      iconColor: Colors.red.shade600,
      label: isWeekend ? "Harga Promo Weekend" : "Harga Promo",
      value: NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(promoPrice),
      labelColor: Colors.red.shade700,
      valueColor: Colors.red.shade700,
    );
  }

  Widget _infoRow({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
    required Color labelColor,
    required Color valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: iconColor, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: labelColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawUrl = event.bannerImage;
    final imageUrl = (rawUrl != null && rawUrl.trim().isNotEmpty)
        ? _appendCacheBust(
            rawUrl.trim(),
            // combine updatedAt + listCacheBust biar refresh bener2 kebaca browser
            event.updatedAt.millisecondsSinceEpoch ^ listCacheBust,
          )
        : null;

    debugPrint('EVENT_CARD id=${event.id} banner=$imageUrl');

    final now = DateTime.now();
    final inPromo = () {
      if (!event.promoEnabled) return false;
      if (event.promoStartDate == null || event.promoEndDate == null)
        return false;
      final d = DateTime(now.year, now.month, now.day);
      final start = event.promoStartDate!.toLocal();
      final end = event.promoEndDate!.toLocal();
      final startDay = DateTime(start.year, start.month, start.day);
      final endDay = DateTime(end.year, end.month, end.day);
      return !d.isBefore(startDay) && !d.isAfter(endDay);
    }();

    final status = _getEventStatus(event);
    final expired = status == _EventStatus.expired;
    final upcoming = status == _EventStatus.upcoming;

    final titleColor = expired ? Colors.grey.shade600 : Colors.grey.shade800;
    final valueColor = expired ? Colors.grey.shade600 : Colors.grey.shade800;
    final labelColor = Colors.grey.shade600;

    final bgGradient = expired
        ? [Colors.grey.shade200, Colors.grey.shade100]
        : (upcoming
              ? [Colors.blue.shade50, Colors.white]
              : [Colors.white, Colors.grey.shade50]);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: bgGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (expired ? Colors.black : Colors.grey).withOpacity(0.15),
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
            Stack(
              children: [
                if (imageUrl != null && imageUrl.isNotEmpty)
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: expired
                        ? ColorFiltered(
                            colorFilter: const ColorFilter.matrix(<double>[
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                            ]),
                            child: Image.network(
                              imageUrl,
                              key: ValueKey(imageUrl),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  _buildImagePlaceholder(expired),
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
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
                            key: ValueKey(imageUrl),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _buildImagePlaceholder(expired),
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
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
                else
                  _buildImagePlaceholder(expired),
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
                          Colors.black.withOpacity(0.7),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ),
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
                        colors: expired
                            ? [Colors.grey.shade500, Colors.grey.shade700]
                            : (upcoming
                                  ? [Colors.blue.shade400, Colors.blue.shade700]
                                  : [
                                      Colors.orange.shade400,
                                      Colors.orange.shade600,
                                    ]),
                      ),
                      borderRadius: BorderRadius.circular(20),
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
                if (inPromo)
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.red.shade400, Colors.red.shade700],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        "PROMO",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                if (expired)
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
                  )
                else if (upcoming)
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.blue.shade400, Colors.blue.shade700],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        "Akan Datang",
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
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                    const SizedBox(height: 14),
                    _infoRow(
                      icon: Icons.location_on_outlined,
                      iconBg: Colors.blue.shade600.withOpacity(0.1),
                      iconColor: expired
                          ? Colors.grey.shade600
                          : Colors.blue.shade600,
                      label: "Lokasi",
                      value: event.location.name,
                      labelColor: labelColor,
                      valueColor: valueColor,
                    ),
                    const SizedBox(height: 10),
                    _infoRow(
                      icon: Icons.calendar_today_outlined,
                      iconBg: Colors.green.shade600.withOpacity(0.1),
                      iconColor: expired
                          ? Colors.grey.shade600
                          : Colors.green.shade600,
                      label: "Tanggal",
                      value:
                          "${_formatDate(event.startDate)} - ${_formatDate(event.endDate)}",
                      labelColor: labelColor,
                      valueColor: valueColor,
                    ),
                    const SizedBox(height: 10),
                    _infoRow(
                      icon: Icons.category_outlined,
                      iconBg: Colors.purple.shade600.withOpacity(0.1),
                      iconColor: expired
                          ? Colors.grey.shade600
                          : Colors.purple.shade600,
                      label: "Kategori",
                      value: event.category.name,
                      labelColor: labelColor,
                      valueColor: valueColor,
                    ),
                    if (inPromo) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.local_offer,
                                  color: Colors.red.shade600,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'PROMO AKTIF',
                                  style: TextStyle(
                                    color: Colors.red.shade700,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (_buildPromoPriceRow(
                                  event: event,
                                  isWeekend: false,
                                ) !=
                                null)
                              _buildPromoPriceRow(
                                event: event,
                                isWeekend: false,
                              )!,
                            if (_buildPromoPriceRow(
                                  event: event,
                                  isWeekend: true,
                                ) !=
                                null)
                              _buildPromoPriceRow(
                                event: event,
                                isWeekend: true,
                              )!,
                            if (event.promoStartDate != null &&
                                event.promoEndDate != null)
                              _infoRow(
                                icon: Icons.schedule,
                                iconBg: Colors.red.shade100,
                                iconColor: Colors.red.shade600,
                                label: "Periode Promo",
                                value:
                                    '${DateFormat('d MMM', 'id_ID').format(event.promoStartDate!)} - ${DateFormat('d MMM yyyy', 'id_ID').format(event.promoEndDate!)}',
                                labelColor: Colors.red.shade700,
                                valueColor: Colors.red.shade700,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: expired ? Colors.grey.shade200 : Colors.grey.shade50,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, c) {
                  final sizes = AppSizes.of(context);
                  final compact = c.maxWidth < 320;
                  final gap = compact ? 8.0 : 12.0;
                  final btnPad = compact
                      ? const EdgeInsets.symmetric(horizontal: 10, vertical: 10)
                      : sizes.buttonPadding;

                  Widget buildBtn({
                    required Color bg,
                    required IconData icon,
                    required String label,
                    required VoidCallback onTap,
                  }) {
                    return SizedBox(
                      height: 42,
                      child: ElevatedButton(
                        onPressed: onTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: bg,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: btnPad,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.max,
                          children: [
                            Icon(icon, size: 18),
                            if (!compact) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }

                  return Row(
                    children: [
                      Expanded(
                        child: buildBtn(
                          bg: expired
                              ? Colors.grey.shade600
                              : Colors.orange.shade600,
                          icon: Icons.edit,
                          label: 'Edit',
                          onTap: onEdit,
                        ),
                      ),
                      SizedBox(width: gap),
                      // ✅ TOMBOL QR BARU
                      Expanded(
                        child: buildBtn(
                          bg: expired
                              ? Colors.grey.shade500
                              : Colors.teal.shade600,
                          icon: Icons.qr_code_2,
                          label: 'QR',
                          onTap: () => _showQrDialog(context),
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        child: buildBtn(
                          bg: expired
                              ? Colors.grey.shade700
                              : Colors.red.shade600,
                          icon: Icons.delete_outline,
                          label: 'Hapus',
                          onTap: onDelete,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
