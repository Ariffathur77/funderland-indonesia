import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/booking/booking_bloc.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/repositories/event_management_repository.dart';
import 'package:funderland_indonesia/screens/content/transaksi/widgets/booking_form.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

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

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 650),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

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
      final name = event.name.toLowerCase();
      final loc = event.location.name.toLowerCase();
      final cat = event.category.name.toLowerCase();
      return name.contains(_searchQuery) ||
          loc.contains(_searchQuery) ||
          cat.contains(_searchQuery);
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

      _fadeController
        ..reset()
        ..forward();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  // ✅ FIX: mobile jangan 1 kolom + ukuran pakai app_responsive
  SliverGridDelegate _gridDelegate(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    // ✅ paksa 2 kolom untuk mobileSmall & mobile (sesuai request kamu)
    final int columns = switch (device) {
      DeviceSize.mobileSmall => 2,
      DeviceSize.mobile => 2,
      DeviceSize.tablet => 3,
      DeviceSize.desktop => 4,
    };

    // ✅ card dibuat lebih pendek biar nggak "segede gaban"
    final double aspect = switch (device) {
      DeviceSize.mobileSmall => 0.84,
      DeviceSize.mobile => 0.78,
      DeviceSize.tablet => 0.82,
      DeviceSize.desktop => 0.90,
    };

    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisSpacing: sizes.gapMd,
      crossAxisSpacing: sizes.gapMd,
      childAspectRatio: aspect,
    );
  }

  EdgeInsets _gridPadding(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);

    final pad = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 14.0,
      DeviceSize.tablet => 20.0,
      DeviceSize.desktop => 24.0,
    };

    return EdgeInsets.all(pad);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    if (_isLoading) {
      return _buildElegantLoadingState(context, sizes);
    }

    if (_error != null) {
      return _buildErrorState(context, sizes);
    }

    if (_activeEvents.isEmpty) {
      return _buildEmptyState(context, sizes);
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: _buildMainContent(context, sizes),
    );
  }

  Widget _buildElegantLoadingState(BuildContext context, AppSizes sizes) {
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
            _buildSearchBar(context, sizes, isLoading: true),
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

  Widget _buildErrorState(BuildContext context, AppSizes sizes) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(28),
        margin: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.red.withOpacity(0.10),
              spreadRadius: 3,
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Colors.red, Colors.redAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(38),
              ),
              child: const Icon(
                Icons.error_outline,
                color: Colors.white,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Terjadi Kesalahan',
              style: GoogleFonts.poppins(
                fontSize: sizes.h3,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Tidak dapat memuat data event',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: sizes.body,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadActiveEvents,
              icon: const Icon(Icons.refresh),
              label: Text(
                'Coba Lagi',
                style: TextStyle(fontSize: sizes.buttonFontSize),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: sizes.buttonPadding,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(sizes.radius),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, AppSizes sizes) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(40),
        margin: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.10),
              spreadRadius: 3,
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.grey.shade400, Colors.grey.shade600],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(38),
              ),
              child: const Icon(
                Icons.event_busy,
                color: Colors.white,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Tidak Ada Event Aktif',
              style: GoogleFonts.poppins(
                fontSize: sizes.h3,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Saat ini belum ada event yang tersedia untuk penjualan tiket',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: sizes.body,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent(BuildContext context, AppSizes sizes) {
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
            _buildSearchBar(context, sizes),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadActiveEvents,
                child: _filteredEvents.isEmpty && _searchQuery.isNotEmpty
                    ? _buildEmptySearchState(context, sizes)
                    : GridView.builder(
                        padding: _gridPadding(context),
                        gridDelegate: _gridDelegate(context),
                        itemCount: _filteredEvents.length,
                        itemBuilder: (context, index) {
                          final event = _filteredEvents[index];
                          return _EventSaleCard(event: event);
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(
    BuildContext context,
    AppSizes sizes, {
    bool isLoading = false,
  }) {
    final device = ResponsiveHelper.deviceSize(context);

    final pad = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 14.0,
      DeviceSize.tablet => 18.0,
      DeviceSize.desktop => 18.0,
    };

    final iconBox = switch (device) {
      DeviceSize.mobileSmall => 38.0,
      DeviceSize.mobile => 40.0,
      DeviceSize.tablet => 44.0,
      DeviceSize.desktop => 44.0,
    };

    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade50],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.10),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        enabled: !isLoading,
        decoration: InputDecoration(
          hintText: 'Cari event...',
          hintStyle: GoogleFonts.poppins(
            color: Colors.grey.shade500,
            fontSize: sizes.body + 2,
          ),
          prefixIcon: Container(
            width: iconBox,
            height: iconBox,
            margin: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Colors.orange, Colors.deepOrange],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: isLoading
                ? const Center(
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : const Icon(Icons.search, color: Colors.white, size: 20),
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.grey),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.grey.shade100,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 14,
          ),
        ),
        style: GoogleFonts.poppins(
          fontSize: sizes.body + 2,
          color: Colors.grey.shade800,
        ),
      ),
    );
  }

  Widget _buildEmptySearchState(BuildContext context, AppSizes sizes) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(40),
        margin: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.10),
              spreadRadius: 3,
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.grey.shade400, Colors.grey.shade600],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(38),
              ),
              child: const Icon(
                Icons.search_off,
                color: Colors.white,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Event Tidak Ditemukan',
              style: GoogleFonts.poppins(
                fontSize: sizes.h3,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Coba kata kunci yang berbeda',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: sizes.body,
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

  const _EventSaleCard({required this.event});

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

  int _effectivePrice(EventManagement e) {
    final now = DateTime.now();
    final isWeekend =
        now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;

    final ticket = e.ticketPrice ?? 0;
    final weekend = e.weekendPrice ?? ticket;
    return isWeekend ? weekend : ticket;
  }

  String _getDisplayPrice(EventManagement e) {
    final priceToShow = _effectivePrice(e);
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(priceToShow);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final titleSize = switch (device) {
      DeviceSize.mobileSmall => sizes.body + 1,
      DeviceSize.mobile => sizes.body + 1,
      DeviceSize.tablet => sizes.h3 - 4,
      DeviceSize.desktop => sizes.h3 - 2,
    };

    final locationSize = switch (device) {
      DeviceSize.mobileSmall => sizes.caption,
      DeviceSize.mobile => sizes.caption,
      DeviceSize.tablet => sizes.body,
      DeviceSize.desktop => sizes.body,
    };

    // ✅ dibuat lebih pendek di mobile biar chip/title gak kepotong
    final gradientHeight = switch (device) {
      DeviceSize.mobileSmall => 76.0,
      DeviceSize.mobile => 84.0,
      DeviceSize.tablet => 115.0,
      DeviceSize.desktop => 125.0,
    };

    final padding = switch (device) {
      DeviceSize.mobileSmall => 10.0,
      DeviceSize.mobile => 12.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 16.0,
    };

    return InkWell(
      onTap: () => _openBookingForm(context),
      borderRadius: BorderRadius.circular(16),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        elevation: 5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              (event.bannerImage != null && event.bannerImage!.isNotEmpty)
                  ? event.bannerImage!
                  : 'https://via.placeholder.com/800x450.png?text=Event',
              fit: BoxFit.cover,
              errorBuilder: (ctx, err, stack) =>
                  Container(color: Colors.grey.shade300),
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
                    colors: [
                      Colors.black.withOpacity(0.82),
                      Colors.transparent,
                    ],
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
                    // ✅ CHIP ATAS: saling menjauh (spaceBetween) + aman dari overflow
                    LayoutBuilder(
                      builder: (context, c) {
                        final maxW = c.maxWidth;

                        // budget width supaya gak saling tabrak
                        final leftMax = maxW * 0.52;
                        final rightMax = maxW * 0.44;

                        // fallback kalo super sempit
                        if (maxW < 210) {
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: leftMax),
                                child: const _InfoChip(
                                  text: "4.8",
                                  icon: Icons.star,
                                  iconColor: Colors.amber,
                                ),
                              ),
                              ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: rightMax),
                                child: _InfoChip(text: _getDisplayPrice(event)),
                              ),
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Flexible(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: leftMax),
                                child: const _InfoChip(
                                  text: "4.8",
                                  icon: Icons.star,
                                  iconColor: Colors.amber,
                                ),
                              ),
                            ),
                            const Spacer(), // ✅ bikin jauh kiri-kanan
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: rightMax),
                              child: _InfoChip(text: _getDisplayPrice(event)),
                            ),
                          ],
                        );
                      },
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
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on,
                              color: Colors.white70,
                              size: 16,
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
}

class _InfoChip extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? iconColor;

  const _InfoChip({required this.text, this.icon, this.iconColor});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final chipPadH = switch (device) {
      DeviceSize.mobileSmall => 8.0,
      DeviceSize.mobile => 10.0,
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.0,
    };

    final chipPadV = switch (device) {
      DeviceSize.mobileSmall => 6.0,
      DeviceSize.mobile => 6.0,
      DeviceSize.tablet => 7.0,
      DeviceSize.desktop => 7.0,
    };

    final textSize = switch (device) {
      DeviceSize.mobileSmall => sizes.caption,
      DeviceSize.mobile => sizes.caption,
      DeviceSize.tablet => sizes.body - 1,
      DeviceSize.desktop => sizes.body - 1,
    };

    final iconSize = switch (device) {
      DeviceSize.mobileSmall => 13.0,
      DeviceSize.mobile => 14.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 14.0,
    };

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: chipPadH,
            vertical: chipPadV,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.32),
            borderRadius: BorderRadius.circular(12),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: iconColor ?? Colors.white, size: iconSize),
                  const SizedBox(width: 5),
                ],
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
      ),
    );
  }
}
