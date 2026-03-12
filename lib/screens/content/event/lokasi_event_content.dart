// lib/screens/content/event/lokasi_event_content.dart
// FULL CODE - LokasiEventContent (responsive + elegant UI + FIX ENTER SUBMIT)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // ✅ NEW: for Shortcuts/Keyboard Enter
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

class LokasiEventContent extends StatefulWidget {
  const LokasiEventContent({super.key});

  @override
  State<LokasiEventContent> createState() => _LokasiEventContentState();
}

class _LokasiEventContentState extends State<LokasiEventContent>
    with TickerProviderStateMixin {
  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  bool _didFetch = false;

  // --- Konstanta desain ---
  static final _primaryColor = Colors.orange;
  static final _surfaceColor = Colors.white;
  static final _textColor = Colors.grey.shade800;
  static final _textLightColor = Colors.grey.shade600;
  static final _cardBorderRadius = BorderRadius.circular(16.0);
  static final _cardShadow = [
    BoxShadow(
      // ignore: deprecated_member_use
      color: Colors.grey.withOpacity(0.1),
      spreadRadius: 2,
      blurRadius: 8,
      offset: const Offset(0, 4),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // ✅ Fetch sekali saja
    if (!_didFetch) {
      _didFetch = true;
      context.read<EventLocationBloc>().add(FetchLocations());
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase().trim();
    });
  }

  List<EventLocation> _filteredLocations(List<EventLocation> locations) {
    if (_searchQuery.isEmpty) return locations;
    return locations.where((location) {
      final name = location.name.toLowerCase();
      final address = location.address.toLowerCase();
      return name.contains(_searchQuery) || address.contains(_searchQuery);
    }).toList();
  }

  void _addLocation(
    String name,
    String address,
    double latitude,
    double longitude,
  ) {
    context.read<EventLocationBloc>().add(
      AddLocations(
        name: name,
        address: address,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  void _updateLocation(
    int id,
    String name,
    String address,
    double latitude,
    double longitude,
  ) {
    context.read<EventLocationBloc>().add(
      UpdateLocation(
        locationId: id,
        name: name,
        address: address,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  void _deleteLocation(int id) {
    context.read<EventLocationBloc>().add(DeleteLocation(locationId: id));
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, color: Colors.green, size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        backgroundColor: Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline,
                  color: Colors.red,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);
    final isMobileSmall = device == DeviceSize.mobileSmall;
    final isMobile = device == DeviceSize.mobile || isMobileSmall;
    final isTablet = device == DeviceSize.tablet;
    final isDesktop = device == DeviceSize.desktop;

    return BlocListener<EventLocationBloc, EventLocationState>(
      listener: (context, state) {
        if (state is LocationLoaded) {
          if (!_fadeController.isCompleted) _fadeController.forward();
        } else if (state is LocationOperationSuccess) {
          _showSuccessSnackBar(state.message);
        } else if (state is LocationError) {
          _showErrorSnackBar(state.error);
        }
      },
      child: BlocBuilder<EventLocationBloc, EventLocationState>(
        builder: (context, state) {
          if (state is LocationLoading || state is LocationInitial) {
            return _buildElegantLoadingState(isMobile: isMobile);
          }

          if (state is LocationError) {
            return _buildErrorState(state.error);
          }

          if (state is LocationLoaded) {
            final filtered = _filteredLocations(state.locations);
            return FadeTransition(
              opacity: _fadeAnimation,
              child: _buildMainLayout(
                context,
                state.locations,
                filtered,
                isMobile: isMobile,
                isTablet: isTablet,
                isDesktop: isDesktop,
              ),
            );
          }

          return _buildErrorState('State tidak dikenali');
        },
      ),
    );
  }

  // ============================================================
  // LOADING
  // ============================================================
  Widget _buildElegantLoadingState({required bool isMobile}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool mobile = isMobile || constraints.maxWidth < 720;

        return SingleChildScrollView(
          padding: EdgeInsets.all(mobile ? 24.0 : 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    height: mobile ? 24 : 28,
                    width: 160,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  if (mobile)
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        shape: BoxShape.circle,
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Container(
                        height: 16,
                        width: 110,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(height: 24),
              if (mobile)
                ...List.generate(
                  5,
                  (index) => Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      title: Container(
                        height: 16,
                        width: 140,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      subtitle: Container(
                        margin: const EdgeInsets.only(top: 8),
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  height: 420,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.white, Colors.grey.shade50],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        // ignore: deprecated_member_use
                        color: Colors.grey.withOpacity(0.1),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // ERROR
  // ============================================================
  Widget _buildErrorState(String? error) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
        margin: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [_surfaceColor, Colors.grey.shade50],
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
                gradient: const LinearGradient(
                  colors: [Colors.red, Colors.redAccent],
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
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error ?? 'Tidak dapat memuat data',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 14, color: _textLightColor),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                context.read<EventLocationBloc>().add(FetchLocations());
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MAIN LAYOUT (RESPONSIVE) - FIX FULL KIRI KANAN DESKTOP/TABLET
  // ============================================================
  Widget _buildMainLayout(
    BuildContext context,
    List<EventLocation> allLocations,
    List<EventLocation> filtered, {
    required bool isMobile,
    required bool isTablet,
    required bool isDesktop,
  }) {
    final sizes = AppSizes.of(context);

    // ✅ desktop/tablet: full tapi gutter tipis
    final widthFactor = (isDesktop || isTablet) ? 0.985 : 1.0;

    // ✅ padding: mobile normal, desktop/tablet tipis
    final EdgeInsets innerPad = isMobile
        ? EdgeInsets.all(sizes.hPadding)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 12);

    final content = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.orange.shade50, Colors.white, Colors.blue.shade50],
        ),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: FractionallySizedBox(
          widthFactor: widthFactor,
          child: SingleChildScrollView(
            padding: EdgeInsets.zero,
            child: Padding(
              padding: innerPad,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isMobile) SizedBox(height: sizes.gapSm),
                  _buildHeader(context, isMobile, sizes),
                  SizedBox(height: sizes.gapMd),
                  if (isMobile) ...[
                    _buildSearchBar(context, sizes),
                    SizedBox(height: sizes.gapLg),
                    if (filtered.isEmpty && _searchQuery.isNotEmpty)
                      _buildEmptySearchState()
                    else if (allLocations.isEmpty)
                      _buildEmptyState()
                    else if (filtered.isEmpty)
                      _buildEmptySearchState()
                    else
                      _buildMobileList(context, filtered, sizes),
                    const SizedBox(height: 90),
                  ] else ...[
                    if (isTablet) ...[
                      _buildSearchBar(context, sizes),
                      SizedBox(height: sizes.gapLg),
                    ],
                    if (filtered.isEmpty && _searchQuery.isNotEmpty)
                      _buildEmptySearchState()
                    else if (allLocations.isEmpty)
                      _buildEmptyState()
                    else
                      _buildStylishDesktopTable(context, filtered),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (isMobile) {
      return Stack(
        children: [
          content,
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton(
              onPressed: () => _showAddOrEditLocationDialog(context),
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
              child: const Icon(Icons.add),
            ),
          ),
        ],
      );
    }

    return content;
  }

  // ============================================================
  // HEADER
  // ============================================================
  Widget _buildHeader(BuildContext context, bool isMobile, AppSizes sizes) {
    return isMobile
        ? _buildMobileHeader(sizes)
        : _buildDesktopHeader(context, sizes);
  }

  Widget _buildMobileHeader(AppSizes sizes) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.blue.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(sizes.radius),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.blue.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Lokasi Event",
            style: GoogleFonts.poppins(
              fontSize: sizes.h3,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: sizes.gapSm),
          Text(
            "Kelola lokasi event dengan mudah",
            style: GoogleFonts.poppins(
              fontSize: sizes.caption,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader(BuildContext context, AppSizes sizes) {
    return Container(
      padding: EdgeInsets.all(sizes.cardPadding + 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_surfaceColor, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: _cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Lokasi Event",
                      style: GoogleFonts.poppins(
                        fontSize: sizes.h2,
                        fontWeight: FontWeight.bold,
                        color: _textColor,
                      ),
                    ),
                    SizedBox(height: sizes.gapSm),
                    Text(
                      "Kelola lokasi event dengan mudah",
                      style: GoogleFonts.poppins(
                        fontSize: sizes.body,
                        color: _textLightColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_primaryColor, Colors.deepOrange],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      // ignore: deprecated_member_use
                      color: _primaryColor.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: () => _showAddOrEditLocationDialog(context),
                  icon: const Icon(Icons.add, size: 20),
                  label: Text(
                    "Tambah Lokasi",
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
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
          SizedBox(height: sizes.gapLg),
          _buildSearchBar(context, sizes),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH + EMPTY STATES
  // ============================================================
  Widget _buildSearchBar(BuildContext context, AppSizes sizes) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_surfaceColor, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: _cardBorderRadius,
        boxShadow: _cardShadow,
      ),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Cari lokasi event...',
          hintStyle: GoogleFonts.poppins(
            color: Colors.grey.shade500,
            fontSize: sizes.body,
          ),
          prefixIcon: Container(
            margin: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [_primaryColor, Colors.deepOrange],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.search, color: Colors.white, size: 20),
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.grey),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
        ),
        style: GoogleFonts.poppins(fontSize: sizes.body, color: _textColor),
      ),
    );
  }

  Widget _buildEmptySearchState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _surfaceColor,
              // ignore: deprecated_member_use
              Colors.grey.shade50.withOpacity(0.8),
              _surfaceColor,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: _cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.grey.shade500, Colors.grey.shade700],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(
                Icons.search_off,
                color: Colors.white,
                size: 40,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Tidak ada lokasi ditemukan',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Coba kata kunci yang berbeda',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 14, color: _textLightColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_off_outlined,
              color: Colors.grey.shade400,
              size: 80,
            ),
            const SizedBox(height: 24),
            Text(
              'Belum Ada Lokasi',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tambahkan lokasi event pertama Anda',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 14, color: _textLightColor),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MOBILE LIST
  // ============================================================
  Widget _buildMobileList(
    BuildContext context,
    List<EventLocation> locations,
    AppSizes sizes,
  ) {
    return Column(
      children: locations.asMap().entries.map((entry) {
        final index = entry.key;
        final location = entry.value;

        final lat = location.latitude;
        final lng = location.longitude;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.white, Colors.grey.shade50],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                // ignore: deprecated_member_use
                color: Colors.grey.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ListTile(
            contentPadding: EdgeInsets.all(sizes.cardPadding),
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade400, Colors.orange.shade600],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  "${index + 1}",
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            title: InkWell(
              onTap: (lat == null || lng == null)
                  ? null
                  : () => _openMap(lat, lng),
              child: Text(
                location.name,
                style: GoogleFonts.poppins(
                  color: Colors.blue.shade700,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                location.address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: sizes.caption,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            trailing: Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.edit,
                      color: Colors.orange.shade600,
                      size: 20,
                    ),
                    onPressed: () => _showAddOrEditLocationDialog(
                      context,
                      location: location,
                    ),
                    tooltip: 'Edit',
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.delete,
                      color: Colors.red.shade600,
                      size: 20,
                    ),
                    onPressed: () =>
                        _showDeleteConfirmDialog(context, location),
                    tooltip: 'Hapus',
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ============================================================
  // DESKTOP TABLE
  // ============================================================
  Widget _buildStylishDesktopTable(
    BuildContext context,
    List<EventLocation> locations,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade600, Colors.blue.shade800],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                _buildTableHeaderCell('No', flex: 1),
                _buildTableHeaderCell('Nama Lokasi', flex: 3),
                _buildTableHeaderCell('Alamat', flex: 4),
                _buildTableHeaderCell('Koordinat', flex: 3),
                _buildTableHeaderCell('Aksi', flex: 2),
              ],
            ),
          ),
          Container(
            constraints: const BoxConstraints(maxHeight: 520),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: locations.length,
              itemBuilder: (context, index) {
                final location = locations[index];
                final isEven = index.isEven;

                final lat = location.latitude;
                final lng = location.longitude;

                return Container(
                  decoration: BoxDecoration(
                    color: isEven ? Colors.white : Colors.grey.shade50,
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade200, width: 1),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 20,
                    ),
                    child: Row(
                      children: [
                        _buildTableCell(_badgeIndex(index + 1), flex: 1),
                        _buildTableCell(
                          InkWell(
                            onTap: (lat == null || lng == null)
                                ? null
                                : () => _openMap(lat, lng),
                            child: Text(
                              location.name,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                color: Colors.blue.shade700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          flex: 3,
                        ),
                        _buildTableCell(
                          Text(
                            location.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              fontSize: 14,
                            ),
                          ),
                          flex: 4,
                        ),
                        _buildTableCell(
                          Text(
                            (lat == null || lng == null)
                                ? 'N/A'
                                : "${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}",
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              fontSize: 14,
                            ),
                          ),
                          flex: 3,
                        ),
                        _buildTableCell(
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _actionIcon(
                                bg: Colors.orange.shade100,
                                icon: Icons.edit,
                                color: Colors.orange.shade700,
                                tooltip: 'Edit Lokasi',
                                onTap: () => _showAddOrEditLocationDialog(
                                  context,
                                  location: location,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _actionIcon(
                                bg: Colors.red.shade100,
                                icon: Icons.delete,
                                color: Colors.red.shade700,
                                tooltip: 'Hapus Lokasi',
                                onTap: () =>
                                    _showDeleteConfirmDialog(context, location),
                              ),
                            ],
                          ),
                          flex: 2,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _badgeIndex(int number) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade400, Colors.orange.shade600],
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Text(
          '$number',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _actionIcon({
    required Color bg,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, color: color, size: 18),
          ),
        ),
      ),
    );
  }

  Widget _buildTableHeaderCell(String text, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          color: Colors.white,
          fontSize: 14,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildTableCell(Widget child, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Center(child: child),
    );
  }

  // ============================================================
  // MAP
  // ============================================================
  Future<void> _openMap(double latitude, double longitude) async {
    if (latitude == 0.0 && longitude == 0.0) {
      _showErrorSnackBar('Koordinat belum valid');
      return;
    }

    final Uri googleMapsUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
    );

    final ok = await launchUrl(
      googleMapsUrl,
      mode: LaunchMode.externalApplication,
    );

    if (!ok) {
      _showErrorSnackBar('Tidak bisa membuka peta');
    }
  }

  // ============================================================
  // DIALOG ADD / EDIT (RESPONSIVE) - FIX ENTER = SIMPAN
  // ============================================================
  void _showAddOrEditLocationDialog(
    BuildContext context, {
    EventLocation? location,
  }) {
    final bool isEditing = location != null;

    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;

    double dialogWidth;
    if (isMobileSmall) {
      dialogWidth = MediaQuery.of(context).size.width * 0.96;
    } else if (isMobile) {
      dialogWidth = MediaQuery.of(context).size.width * 0.92;
    } else if (device == DeviceSize.tablet) {
      dialogWidth = 640;
    } else {
      dialogWidth = 720;
    }

    final nameController = TextEditingController(text: location?.name ?? '');
    final addressController = TextEditingController(
      text: location?.address ?? '',
    );
    final latController = TextEditingController(
      text: (location?.latitude == null) ? '' : '${location!.latitude}',
    );
    final lonController = TextEditingController(
      text: (location?.longitude == null) ? '' : '${location!.longitude}',
    );

    // ✅ Focus nodes (enter -> next / done)
    final nameFocus = FocusNode();
    final addressFocus = FocusNode();
    final latFocus = FocusNode();
    final lonFocus = FocusNode();

    void submit(BuildContext dialogContext) {
      final name = nameController.text.trim();
      final address = addressController.text.trim();
      final lat = double.tryParse(latController.text.trim());
      final lng = double.tryParse(lonController.text.trim());

      if (name.isEmpty || address.isEmpty || lat == null || lng == null) {
        _showErrorSnackBar('Mohon lengkapi data & koordinat valid');
        return;
      }

      if (isEditing) {
        _updateLocation(location.id, name, address, lat, lng);
      } else {
        _addLocation(name, address, lat, lng);
      }

      Navigator.of(dialogContext).pop();
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        final maxH = MediaQuery.of(dialogContext).size.height * 0.72;

        return Shortcuts(
          shortcuts: const <ShortcutActivator, Intent>{
            // ✅ Enter / NumpadEnter will trigger ActivateIntent
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
          },
          child: Actions(
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (intent) {
                  // ✅ Optional: kalau address multiline di mobile, biarkan Enter jadi newline.
                  if (isMobile && addressFocus.hasFocus) return null;
                  submit(dialogContext);
                  return null;
                },
              ),
            },
            child: Focus(
              autofocus: true,
              child: AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: _cardBorderRadius),
                title: Text(
                  isEditing ? 'Edit Lokasi' : 'Tambah Lokasi Baru',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: sizes.h3,
                  ),
                ),
                content: SizedBox(
                  width: dialogWidth,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxH),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _dialogField(
                            controller: nameController,
                            label: 'Nama Lokasi',
                            icon: Icons.location_city,
                            focusNode: nameFocus,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => FocusScope.of(
                              dialogContext,
                            ).requestFocus(addressFocus),
                          ),
                          _dialogField(
                            controller: addressController,
                            label: 'Alamat Lengkap',
                            icon: Icons.location_on_outlined,
                            maxLines: isMobile ? 2 : 1,
                            focusNode: addressFocus,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => FocusScope.of(
                              dialogContext,
                            ).requestFocus(latFocus),
                          ),
                          _dialogField(
                            controller: latController,
                            label: 'Latitude',
                            icon: Icons.explore_outlined,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            focusNode: latFocus,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => FocusScope.of(
                              dialogContext,
                            ).requestFocus(lonFocus),
                          ),
                          _dialogField(
                            controller: lonController,
                            label: 'Longitude',
                            icon: Icons.gps_fixed,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            focusNode: lonFocus,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => submit(
                              dialogContext,
                            ), // ✅ enter on last field = submit
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                actions: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Batal'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: sizes.buttonPadding,
                        ),
                        onPressed: () => submit(dialogContext),
                        child: const Text('Simpan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _dialogField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,

    // ✅ NEW: focus + action + submit
    FocusNode? focusNode,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          filled: true,
          fillColor: Colors.grey.shade50,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // DELETE CONFIRM
  // ============================================================
  void _showDeleteConfirmDialog(BuildContext context, EventLocation location) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.0),
          ),
          elevation: 10,
          backgroundColor: Colors.white,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: [Colors.white, Colors.red.shade50],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.red.shade600,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Konfirmasi Hapus',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Apakah Anda yakin ingin menghapus lokasi ini?',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on,
                              color: Colors.orange.shade600,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                location.name,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange.shade800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        location.address,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Batal',
                        style: GoogleFonts.poppins(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.red.shade400, Colors.red.shade600],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            // ignore: deprecated_member_use
                            color: Colors.red.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () {
                          _deleteLocation(location.id);
                          Navigator.of(dialogContext).pop();
                        },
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
                        child: Text(
                          'Hapus',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
