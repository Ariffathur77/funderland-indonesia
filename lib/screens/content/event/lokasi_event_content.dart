import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

// Widget utama untuk Lokasi Event
class LokasiEventContent extends StatefulWidget {
  const LokasiEventContent({super.key});

  @override
  State<LokasiEventContent> createState() => _LokasiEventContentState();
}

class _LokasiEventContentState extends State<LokasiEventContent>
    with TickerProviderStateMixin {
  bool _isLoading = true;
  String? _error;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // --- Konstanta Desain untuk Elegansi & Konsistensi ---
  static final _primaryColor = Colors.orange;
  static final _primaryColorLight = Colors.orange.shade100;
  static final _backgroundColor = Colors.grey.shade100;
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
      offset: const Offset(0, 4), // bayangan halus ke bawah
    ),
  ];
  // --- Akhir Konstanta Desain ---

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Initialize bloc and load locations if not already loaded
    final bloc = context.read<EventLocationBloc>();
    if (bloc.state is LocationInitial) {
      bloc.add(FetchLocations());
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
      _searchQuery = _searchController.text.toLowerCase();
    });
  }

  List<EventLocation> get _filteredLocations {
    final locations =
        (context.read<EventLocationBloc>().state as LocationLoaded?)
            ?.locations ??
        [];
    if (_searchQuery.isEmpty) return locations;
    return locations.where((location) {
      return location.name.toLowerCase().contains(_searchQuery) ||
          location.address.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  // Remove _loadLocations method as we now use bloc

  Future<void> _addLocation(
    String name,
    String address,
    double latitude,
    double longitude,
  ) async {
    context.read<EventLocationBloc>().add(
      AddLocations(
        name: name,
        address: address,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  Future<void> _updateLocation(
    int id,
    String name,
    String address,
    double latitude,
    double longitude,
  ) async {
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

  Future<void> _deleteLocation(int id) async {
    context.read<EventLocationBloc>().add(DeleteLocation(locationId: id));
  }

  // Desain SnackBar Anda sudah bagus, tidak perlu diubah.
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

  // Desain SnackBar Anda sudah bagus, tidak perlu diubah.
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
    return BlocListener<EventLocationBloc, EventLocationState>(
      listener: (context, state) {
        if (state is LocationLoaded) {
          setState(() {
            _isLoading = false;
            _error = null;
          });
          _fadeController.forward();
        } else if (state is LocationLoading) {
          setState(() {
            _isLoading = true;
            _error = null;
          });
        } else if (state is LocationError) {
          setState(() {
            _isLoading = false;
            _error = state.error;
          });
        } else if (state is LocationOperationSuccess) {
          _showSuccessSnackBar(state.message);
        }
      },
      child: BlocBuilder<EventLocationBloc, EventLocationState>(
        builder: (context, state) {
          if (_isLoading) {
            return _buildElegantLoadingState();
          }

          if (_error != null) {
            return _buildErrorState();
          }

          final locations = (state as LocationLoaded?)?.locations ?? [];
          return FadeTransition(
            opacity: _fadeAnimation,
            child: _buildMainLayout(context, locations),
          );
        },
      ),
    );
  }

  // Refinement: Tweak warna agar sesuai konstanta
  Widget _buildElegantLoadingState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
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
              color: _primaryColor.withOpacity(0.1),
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
                  colors: [_primaryColor, Colors.deepOrange],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(
                Icons.location_on,
                color: Colors.white,
                size: 40,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Memuat Lokasi Event...',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
                strokeWidth: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Refinement: Tweak warna agar sesuai konstanta
  Widget _buildErrorState() {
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
              _error ?? 'Tidak dapat memuat data',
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

  // Refinement: Ganti background dan atur padding responsif
  Widget _buildMainLayout(BuildContext context, List<EventLocation> locations) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.orange.shade50, Colors.white, Colors.blue.shade50],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool isMobile = constraints.maxWidth < 600;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, isMobile),
                const SizedBox(height: 24),
                _buildSearchBar(context),
                const SizedBox(height: 24),
                if (_filteredLocations.isEmpty && _searchQuery.isNotEmpty)
                  _buildEmptySearchState()
                else if (_filteredLocations.isEmpty && _searchQuery.isEmpty)
                  _buildEmptyState()
                else if (isMobile)
                  _buildMobileList(context, _filteredLocations)
                else
                  _buildDesktopTable(context, _filteredLocations, constraints),
              ],
            ),
          );
        },
      ),
    );
  }

  // Refinement: Terapkan konstanta desain
  Widget _buildSearchBar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_surfaceColor, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: _cardBorderRadius, // Terapkan border radius konsisten
        boxShadow: _cardShadow, // Terapkan shadow konsisten
      ),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Cari lokasi event...',
          hintStyle: GoogleFonts.poppins(
            color: Colors.grey.shade500,
            fontSize: 16,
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
            child: Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: const Icon(Icons.search, color: Colors.white, size: 20),
            ),
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.grey),
                  onPressed: () {
                    _searchController.clear();
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
        ),
        style: GoogleFonts.poppins(fontSize: 16, color: _textColor),
      ),
    );
  }

  // Refinement: Terapkan konstanta dan perbaiki hardcoded color
  Widget _buildEmptySearchState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(48),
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
                // Fix: Ganti hardcoded color dengan Colors.grey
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

  // Tambahan: State jika data dari awal memang kosong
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

  // Refinement: Perbesar font title header
  Widget _buildHeader(BuildContext context, bool isMobile) {
    final buttonStyle = ElevatedButton.styleFrom(
      backgroundColor: _primaryColor,
      foregroundColor: Colors.white,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          "Lokasi Event",
          style: GoogleFonts.poppins(
            // Perbesar font size agar lebih jelas
            fontSize: isMobile ? 24 : 28,
            fontWeight: FontWeight.bold,
            color: _textColor,
          ),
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
            contentPadding: const EdgeInsets.all(16),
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
              onTap: () =>
                  _openMap(location.latitude ?? 0.0, location.longitude ?? 0.0),
              child: Text(
                location.name,
                style: GoogleFonts.poppins(
                  color: Colors.blue.shade700,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
            subtitle: Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                location.address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.blue.shade700,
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
                    icon: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Icon(
                        Icons.edit,
                        color: Colors.orange.shade600,
                        size: 20,
                      ),
                    ),
                    onPressed: () => _showAddOrEditLocationDialog(
                      context,
                      location: location,
                    ),
                    tooltip: 'Edit',
                  ),
                  IconButton(
                    icon: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Icon(
                        Icons.delete,
                        color: Colors.red.shade600,
                        size: 20,
                      ),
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

  // --- REFINEMENT BESAR: Tablet Grid ---
  // Mendesain ulang card agar lebih terstruktur (Header, Body, Footer)

  // --- REFINEMENT BESAR: Desktop Table ---
  // Membersihkan desain tabel agar lebih minimalis dan elegan
  Widget _buildDesktopTable(
    BuildContext context,
    List<EventLocation> locations,
    BoxConstraints constraints,
  ) {
    final headerStyle = GoogleFonts.poppins(
      fontWeight: FontWeight.w600,
      color: _textColor,
      fontSize: 16,
    );
    final cellStyle = GoogleFonts.poppins(fontSize: 14);

    return Container(
      decoration: BoxDecoration(
        color: _surfaceColor, // Latar belakang putih bersih
        borderRadius: _cardBorderRadius,
        boxShadow: _cardShadow,
      ),
      child: ClipRRect(
        borderRadius: _cardBorderRadius,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(
                // ignore: deprecated_member_use
                _primaryColorLight.withOpacity(0.5),
              ),
              headingTextStyle: headerStyle,
              dataTextStyle: cellStyle,
              columnSpacing: 24,
              horizontalMargin: 24,
              columns: const [
                DataColumn(label: Text('#')), // Ganti 'No' jadi '#'
                DataColumn(label: Text('Nama Lokasi')),
                DataColumn(label: Text('Alamat')),
                DataColumn(label: Text('Aksi')),
              ],
              rows: locations.asMap().entries.map((entry) {
                final index = entry.key;
                final location = entry.value;
                return DataRow(
                  color: WidgetStateProperty.resolveWith<Color?>((
                    Set<WidgetState> states,
                  ) {
                    if (states.contains(WidgetState.hovered)) {
                      // ignore: deprecated_member_use
                      return _primaryColor.withOpacity(0.1);
                    }
                    // Warna zebra cross yang lebih halus
                    return index.isEven
                        // ignore: deprecated_member_use
                        ? _backgroundColor.withOpacity(0.5)
                        : _surfaceColor;
                  }),
                  cells: [
                    // 1. Sel Nomor (Dibuat lebih simpel)
                    DataCell(
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          '${index + 1}',
                          style: GoogleFonts.poppins(
                            color: _textColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    // 2. Sel Nama Lokasi (Perjelas dengan ikon)
                    DataCell(
                      InkWell(
                        onTap: () => _openMap(
                          location.latitude ?? 0.0,
                          location.longitude ?? 0.0,
                        ),
                        child: Row(
                          children: [
                            Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Icon(
                                Icons.map_outlined,
                                size: 16,
                                color: Colors.blue.shade600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              location.name,
                              style: GoogleFonts.poppins(
                                color: Colors.blue.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // 3. Sel Alamat (Perjelas dengan ikon)
                    DataCell(
                      Row(
                        children: [
                          Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: Icon(
                              Icons.place_outlined,
                              size: 16,
                              color: _textLightColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Expanded agar alamat tidak overflow
                          Expanded(
                            child: Text(
                              location.address,
                              style: GoogleFonts.poppins(
                                color: _textLightColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // 4. Sel Aksi (Desain Anda sudah bagus)
                    DataCell(
                      Container(
                        decoration: BoxDecoration(
                          color: _backgroundColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Shimmer.fromColors(
                                baseColor: Colors.grey[300]!,
                                highlightColor: Colors.grey[100]!,
                                child: Icon(
                                  Icons.edit_outlined,
                                  color: _primaryColor,
                                  size: 20,
                                ),
                              ),
                              onPressed: () => _showAddOrEditLocationDialog(
                                context,
                                location: location,
                              ),
                              tooltip: 'Edit Lokasi',
                            ),
                            Container(
                              height: 32,
                              width: 1,
                              color: Colors.grey.shade300,
                            ),
                            IconButton(
                              icon: Shimmer.fromColors(
                                baseColor: Colors.grey[300]!,
                                highlightColor: Colors.grey[100]!,
                                child: Icon(
                                  Icons.delete_outline,
                                  color: Colors.red.shade500,
                                  size: 20,
                                ),
                              ),
                              onPressed: () =>
                                  _showDeleteConfirmDialog(context, location),
                              tooltip: 'Hapus Lokasi',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  // --- PERBAIKAN PENTING ---
  // Menggunakan URL Google Maps yang benar dan lebih robust
  Future<void> _openMap(double latitude, double longitude) async {
    // Membuat URL Google Maps yang universal
    final Uri googleMapsUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
    );

    // Coba buka di aplikasi Google Maps
    if (!await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication)) {
      // Jika gagal (misal tidak ada app), coba buka di browser
      final Uri webUrl = Uri.parse(
        'https://maps.google.com/?q=$latitude,$longitude',
      );
      if (!await launchUrl(webUrl, mode: LaunchMode.externalApplication)) {
        // Jika gagal total, tampilkan error
        _showErrorSnackBar('Tidak bisa membuka peta');
      }
    }
  }

  // Desain dialog Anda sudah bagus, hanya perlu penyesuaian warna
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
            borderRadius: _cardBorderRadius, // Terapkan border radius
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
                // Desain TextField Anda sudah bagus
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Nama Lokasi',
                    prefixIcon: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: const Icon(Icons.location_city),
                    ),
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
                    prefixIcon: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: const Icon(Icons.location_on_outlined),
                    ),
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
                    prefixIcon: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: const Icon(Icons.explore_outlined),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: lonController,
                  decoration: InputDecoration(
                    labelText: 'Longitude',
                    prefixIcon: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: const Icon(Icons.gps_fixed),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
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
                backgroundColor: _primaryColor, // Terapkan warna utama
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
      builder: (dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.0),
          ),
          elevation: 10,
          backgroundColor: Colors.white,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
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
                // Warning Icon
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
                // Title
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
                // Content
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
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Icon(
                                Icons.location_on,
                                color: Colors.orange.shade600,
                                size: 20,
                              ),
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
                // Actions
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
