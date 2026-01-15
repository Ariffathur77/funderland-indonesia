import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/booking/booking_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/repositories/event_management_repository.dart';
import 'package:funderland_indonesia/screens/content/transaksi/widgets/booking_form.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:ui';

class PenjualanTiketContent extends StatefulWidget {
  const PenjualanTiketContent({super.key});

  @override
  State<PenjualanTiketContent> createState() => _PenjualanTiketContentState();
}

class _PenjualanTiketContentState extends State<PenjualanTiketContent>
    with TickerProviderStateMixin {
  List<EventManagement> _activeEvents = [];
  bool _isLoading = true;
  String? _error;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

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
    _loadActiveEvents();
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

  List<EventManagement> get _filteredEvents {
    if (_searchQuery.isEmpty) return _activeEvents;
    return _activeEvents.where((event) {
      return event.name.toLowerCase().contains(_searchQuery) ||
          event.location.name.toLowerCase().contains(_searchQuery) ||
          event.category.name.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  Future<void> _loadActiveEvents() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final eventRepo = context.read<EventManagementRepository>();
      final events = await eventRepo.getActiveEvents(useCustomerToken: true);

      if (!mounted) return;

      setState(() {
        _activeEvents = events;
        _isLoading = false;
      });
      _fadeController.forward();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  bool _isMobile(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return w < 768; // sama kayak pattern kamu di Home
  }

  SliverGridDelegate _gridDelegate(BuildContext context) {
    final isMobile = _isMobile(context);

    // ✅ MOBILE: pakai 2 kolom (lebih rapat, card tidak "segede gaban")
    if (isMobile) {
      return const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.78, // lebih pendek biar card tidak tinggi banget
      );
    }

    // ✅ TABLET/DESKTOP: tetap seperti code kamu (jangan diubah)
    return const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 400,
      mainAxisSpacing: 24,
      crossAxisSpacing: 24,
      childAspectRatio: 0.85,
    );
  }

  EdgeInsets _gridPadding(BuildContext context) {
    final isMobile = _isMobile(context);
    return EdgeInsets.all(isMobile ? 14 : 24);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildElegantLoadingState(context);
    }

    if (_error != null) {
      return _buildErrorState();
    }

    if (_activeEvents.isEmpty) {
      return _buildEmptyState();
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: _buildMainContent(context),
    );
  }

  Widget _buildElegantLoadingState(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.grey.shade50, Colors.white, Colors.grey.shade50],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            _buildSearchBar(),
            Expanded(
              child: GridView.builder(
                padding: _gridPadding(context),
                gridDelegate: _gridDelegate(context),
                itemCount: 6,
                itemBuilder: (context, index) {
                  return Shimmer.fromColors(
                    baseColor: ShimmerWidgets.baseColor,
                    highlightColor: ShimmerWidgets.highlightColor,
                    child: ShimmerWidgets.eventSaleCardShimmer(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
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
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Tidak dapat memuat data event',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadActiveEvents,
              icon: Shimmer.fromColors(
                baseColor: ShimmerWidgets.baseColor,
                highlightColor: ShimmerWidgets.highlightColor,
                child: const Icon(Icons.refresh),
              ),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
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
              child: Shimmer.fromColors(
                baseColor: ShimmerWidgets.baseColor,
                highlightColor: ShimmerWidgets.highlightColor,
                child: const Icon(
                  Icons.event_busy,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Tidak Ada Event Aktif',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Saat ini belum ada event yang tersedia untuk penjualan tiket',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.grey.shade50, Colors.white, Colors.grey.shade50],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            _buildSearchBar(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadActiveEvents,
                child: _filteredEvents.isEmpty && _searchQuery.isNotEmpty
                    ? _buildEmptySearchState()
                    : GridView.builder(
                        padding: _gridPadding(context),
                        gridDelegate: _gridDelegate(context),
                        itemCount: _filteredEvents.length,
                        itemBuilder: (context, index) {
                          final event = _filteredEvents[index];
                          return _EventSaleCard(
                            event: event,
                            isMobile: _isMobile(context),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade50],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Cari event...',
          hintStyle: GoogleFonts.poppins(
            color: Colors.grey.shade500,
            fontSize: 16,
          ),
          prefixIcon: Container(
            margin: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Colors.orange, Colors.deepOrange],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Shimmer.fromColors(
              baseColor: ShimmerWidgets.baseColor,
              highlightColor: ShimmerWidgets.highlightColor,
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
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.grey.shade100,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
        ),
        style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey.shade800),
      ),
    );
  }

  Widget _buildEmptySearchState() {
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
              child: Shimmer.fromColors(
                baseColor: ShimmerWidgets.baseColor,
                highlightColor: ShimmerWidgets.highlightColor,
                child: const Icon(
                  Icons.search_off,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Event Tidak Ditemukan',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Coba kata kunci yang berbeda',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventSaleCard extends StatelessWidget {
  final EventManagement event;
  final bool isMobile;

  const _EventSaleCard({required this.event, required this.isMobile});

  void _openBookingForm(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => BlocProvider(
        create: (context) =>
            BookingBloc(bookingRepository: context.read<BookingRepository>()),
        child: BookingForm(event: event),
      ),
    );
  }

  String _getDisplayPrice(EventManagement event) {
    final now = DateTime.now();
    final isWeekend = now.weekday == 6 || now.weekday == 7;
    final priceToShow = isWeekend ? event.weekendPrice : event.ticketPrice;

    final priceFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return priceFormatter.format(priceToShow);
  }

  @override
  Widget build(BuildContext context) {
    final titleSize = isMobile ? 14.5 : 22.0;
    final locationSize = isMobile ? 11.5 : 14.0;
    final gradientHeight = isMobile ? 110.0 : 150.0;
    final padding = isMobile ? 12.0 : 16.0;

    return InkWell(
      onTap: () => _openBookingForm(context),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        elevation: 5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              event.bannerImage ?? 'URL_DEFAULT_JIKA_KOSONG',
              fit: BoxFit.cover,
              errorBuilder: (ctx, err, stack) => Container(color: Colors.grey),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: gradientHeight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black.withOpacity(0.8), Colors.transparent],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.all(padding),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Shimmer.fromColors(
                          baseColor: ShimmerWidgets.baseColor,
                          highlightColor: ShimmerWidgets.highlightColor,
                          child: _buildInfoChip(
                            icon: Icons.star,
                            text: "4.8",
                            iconColor: Colors.amber,
                            isMobile: isMobile,
                          ),
                        ),
                        _buildInfoChip(
                          text: _getDisplayPrice(event),
                          isMobile: isMobile,
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.name,
                          style: GoogleFonts.poppins(
                            fontSize: titleSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            shadows: const [
                              Shadow(blurRadius: 2, color: Colors.black54),
                            ],
                          ),
                          maxLines: isMobile ? 2 : 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: const Icon(
                                Icons.location_on,
                                color: Colors.white70,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                event.location.name,
                                style: GoogleFonts.poppins(
                                  fontSize: locationSize,
                                  color: Colors.white70,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip({
    String? text,
    IconData? icon,
    Color? iconColor,
    required bool isMobile,
  }) {
    final chipPadH = isMobile ? 8.0 : 10.0;
    final chipPadV = isMobile ? 5.0 : 6.0;
    final textSize = isMobile ? 10.5 : 12.0;
    final iconSize = isMobile ? 12.0 : 14.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: chipPadH,
            vertical: chipPadV,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.3),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null)
                Shimmer.fromColors(
                  baseColor: ShimmerWidgets.baseColor,
                  highlightColor: ShimmerWidgets.highlightColor,
                  child: Icon(
                    icon,
                    color: iconColor ?? Colors.white,
                    size: iconSize,
                  ),
                ),
              if (icon != null && text != null) const SizedBox(width: 4),
              if (text != null)
                Text(
                  text,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: textSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
