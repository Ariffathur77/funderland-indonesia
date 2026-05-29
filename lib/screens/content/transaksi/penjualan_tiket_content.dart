import 'dart:async';
import 'dart:ui';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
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

/// ✅ Enum untuk pilihan metode pembayaran
enum PaymentChoice { cash, nonCash }

/// ✅ Dialog helper untuk memilih metode pembayaran - dinamis sesuai event setting
Future<PaymentChoice?> showPaymentChoiceDialog(
  BuildContext context, {
  required bool allowCash,
  required bool allowNonCash,
}) {
  // ✅ kalau cuma 1 opsi -> auto return tanpa dialog
  if (allowCash && !allowNonCash) return Future.value(PaymentChoice.cash);
  if (!allowCash && allowNonCash) return Future.value(PaymentChoice.nonCash);
  if (!allowCash && !allowNonCash) return Future.value(null);

  return showDialog<PaymentChoice>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    builder: (ctx) {
      return AlertDialog(
        title: const Text('Pilih Metode Pembayaran'),
        content: const Text('Silakan pilih metode pembayaran sebelum lanjut.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          if (allowCash)
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(ctx, PaymentChoice.cash),
              icon: const Icon(Icons.payments),
              label: const Text('Tunai'),
            ),
          if (allowNonCash)
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(ctx, PaymentChoice.nonCash),
              icon: const Icon(Icons.qr_code_2),
              label: const Text('Non Tunai'),
            ),
        ],
      );
    },
  );
}

/// ✅ Check if current user is kasir
bool _isKasir(AuthState authState) {
  if (authState is! AuthAuthenticated) return false;
  final roleLower = authState.user.role.name.toLowerCase().trim();
  return roleLower == 'kasir' ||
      roleLower.contains('kasir') ||
      roleLower == 'cashier';
}

bool _canUseCash(AuthState authState) {
  if (authState is! AuthAuthenticated) return false;

  final role = authState.user.role.name.toLowerCase().trim();

  // ✅ cash hanya untuk staff
  return role == 'kasir' ||
      role.contains('kasir') ||
      role == 'cashier' ||
      role == 'admin' ||
      role.contains('admin') ||
      role == 'superadmin' ||
      role.contains('super');
}

class PenjualanTiketContent extends StatefulWidget {
  final EventManagement? initialEvent;
  final int? pendingEventId;
  const PenjualanTiketContent({
    super.key,
    this.initialEvent,
    this.pendingEventId,
  });

  @override
  State<PenjualanTiketContent> createState() => _PenjualanTiketContentState();
}

class _PenjualanTiketContentState extends State<PenjualanTiketContent>
    with TickerProviderStateMixin {
  List<EventManagement> _activeEvents = [];
  bool _isLoading = true;
  String? _error;

  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());
  Set<String> _holidayDates = {};

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  final ScrollController _scrollController = ScrollController();
  bool _initialEventHandled = false;

  @override
  void initState() {
    super.initState();

    // ✅ pendingEventId handler
    if (widget.pendingEventId != null && widget.initialEvent == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchAndOpenEvent(widget.pendingEventId!);
      });
    }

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

  Future<void> _fetchAndOpenEvent(int eventId) async {
    try {
      final repo = context.read<EventManagementRepository>();
      final event = await repo.getEventById(eventId, useCustomerToken: true);
      if (!mounted) return;
      await _openBookingFormForEvent(context, event); // ✅ tambah await
    } catch (e) {
      debugPrint('[PenjualanTiket] Failed to fetch event $eventId: $e');
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openBookingFormForEvent(
    BuildContext context,
    EventManagement event,
  ) async {
    // ✅ Cek holiday untuk tanggal hari ini sebelum buka form
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    try {
      final repo = context.read<EventManagementRepository>();
      final result = await repo.checkHolidays(
        startDate: dateStr,
        endDate: dateStr,
      );
      final premiumDates = List<String>.from(result['all_premium_dates'] ?? []);
      if (premiumDates.contains(dateStr)) {
        _holidayDates.add(dateStr);
      } else {
        _holidayDates.remove(dateStr);
      }
    } catch (e) {
      debugPrint('checkHoliday error: $e');
    }

    if (!context.mounted) return;

    showDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => BlocProvider(
        create: (context) =>
            BookingBloc(bookingRepository: context.read<BookingRepository>()),
        child: BookingForm(
          event: event,
          paymentMethod: 'MIDTRANS',
          initialDate: _selectedDate, // ✅ sekarang valid
          holidayDates: _holidayDates, // ✅ sekarang valid + sudah dicek
        ),
      ),
    );
  }

  // ============================================================
  // ✅ FIX: Normalisasi banner URL
  // ============================================================
  String? _normalizeBannerUrl(String? url) {
    if (url == null) return null;
    var u = url.trim();
    if (u.isEmpty) return null;

    // 🚫 jangan pakai blob untuk list card
    if (u.startsWith('blob:')) return null;

    if (u.startsWith('//')) u = 'https:$u';
    if (u.startsWith('http://')) u = 'https://${u.substring(7)}';

    // fix /uploads/uploads/...
    u = u.replaceFirst('/uploads/uploads/', '/uploads/');

    // kalau backend kirim path saja
    if (u.startsWith('/uploads/')) {
      u = 'https://funderlandindonesia.com$u';
    }

    return u;
  }

  // ============================================================
  // ✅ FIX: Cache bust STABIL pakai updatedAt (WEB only)
  // - URL cuma berubah kalau updatedAt berubah
  // - Tidak boros request seperti DateTime.now()
  // ============================================================
  String _bustWithUpdatedAt(String url, DateTime updatedAt) {
    if (!kIsWeb) return url;
    final base = url.split('?').first;
    final ts = updatedAt.millisecondsSinceEpoch;
    return '$base?v=$ts';
  }

  EventManagement _fixEventBanner(EventManagement e) {
    final fixed = _normalizeBannerUrl(e.bannerImage);
    if (fixed == null) return e;

    final finalUrl = _bustWithUpdatedAt(fixed, e.updatedAt);

    // kalau sama, balikin object asli
    if (finalUrl == e.bannerImage) return e;

    return e.copyWith(bannerImage: finalUrl);
  }

  // ============================================================
  // ✅ FILTER: buang event yang sudah berakhir
  // ✅ LABEL: event yang akan datang ditandai "Akan Datang"
  // ============================================================
  DateTime _toLocal(DateTime d) => d.toLocal();

  bool _isEnded(EventManagement e, DateTime now) {
    // GANTI field ini kalau di model kamu beda nama:
    // contoh: e.endAt / e.endDate / e.endTime
    final end = _toLocal(e.endDate);
    return end.isBefore(now);
  }

  bool _isUpcoming(EventManagement e, DateTime now) {
    // GANTI field ini kalau di model kamu beda nama:
    // contoh: e.startAt / e.startDate / e.startTime
    final start = _toLocal(e.startDate);
    return start.isAfter(now);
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
      final repo = context.read<EventManagementRepository>();

      int? locationId;
      final authState = context.read<AuthBloc>().state;
      final isStaffLoggedIn = authState is AuthAuthenticated; // ✅

      if (isStaffLoggedIn) {
        print("[PenjualanTiket] user role: ${authState.user.role.name}");
        print(
          "[PenjualanTiket] accessibleLocations: ${authState.user.accessibleLocations}",
        );
        print(
          "[PenjualanTiket] currentLocation: ${authState.user.currentLocation}",
        );
        print("[PenjualanTiket] locationIds: ${authState.user.locationIds}");

        if (_isKasir(authState)) {
          locationId = authState.user.currentLocationId;
          print(
            "[PenjualanTiket] Kasir - using currentLocationId: $locationId",
          );
        } else {
          print("[PenjualanTiket] Non-kasir - showing all events");
        }
      } else {
        print("[PenjualanTiket] Not authenticated or unknown state");
      }

      final res = await repo.getEvents(
        page: 1,
        perPage: 100,
        locationId: locationId,
        useCustomerToken: !isStaffLoggedIn, // ✅ staff=false, customer=true
      );

      final now = DateTime.now();

      if (res['events'] is List && (res['events'] as List).isNotEmpty) {
        final firstEvent = (res['events'] as List).first;
        print("[PenjualanTiket] Event name: ${firstEvent.name}");
        print("[PenjualanTiket] ticketPrice: ${firstEvent.ticketPrice}");
        print("[PenjualanTiket] weekendPrice: ${firstEvent.weekendPrice}");
        print(
          "[PenjualanTiket] saleEvents count: ${firstEvent.saleEvents.length}",
        );
        if (firstEvent.saleEvents.isNotEmpty) {
          print(
            "[PenjualanTiket] First saleEvent: ticketType=${firstEvent.saleEvents.first.ticketType}, dayType=${firstEvent.saleEvents.first.dayType}, price=${firstEvent.saleEvents.first.price}",
          );
        }
      }

      final events = (res['events'] as List<EventManagement>)
          .map(_fixEventBanner)
          .where((e) => !_isEnded(e, now))
          .toList();

      events.sort((a, b) {
        final aUpcoming = _isUpcoming(a, now);
        final bUpcoming = _isUpcoming(b, now);
        if (aUpcoming != bUpcoming) return aUpcoming ? -1 : 1;

        final as = a.startDate.toLocal();
        final bs = b.startDate.toLocal();
        return as.compareTo(bs);
      });

      if (!mounted) return;

      setState(() {
        _activeEvents = events;
        _isLoading = false;
      });

      _fadeController
        ..reset()
        ..forward();

      if (widget.initialEvent != null && !_initialEventHandled) {
        _initialEventHandled = true;

        final target = _activeEvents.firstWhere(
          (e) => e.id == widget.initialEvent!.id,
          orElse: () => widget.initialEvent!,
        );

        await Future.delayed(const Duration(milliseconds: 400));
        if (!mounted) return;

        _openBookingFormForEvent(context, target);
      }
    } catch (e, st) {
      print('[PenjualanTiket] ERROR: $e');
      print('[PenjualanTiket] STACK: $st');
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  SliverGridDelegate _gridDelegate(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final int columns = switch (device) {
      DeviceSize.mobileSmall => 2,
      DeviceSize.mobile => 2,
      DeviceSize.tablet => 3,
      DeviceSize.desktop => 4,
    };

    final double aspect = switch (device) {
      DeviceSize.mobileSmall => 0.75,
      DeviceSize.mobile => 0.70,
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

class _EventSaleCard extends StatefulWidget {
  final EventManagement event;

  const _EventSaleCard({required this.event});

  @override
  State<_EventSaleCard> createState() => _EventSaleCardState();
}

class _EventSaleCardState extends State<_EventSaleCard> {
  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());
  Set<String> _holidayDates = {};

  @override
  void initState() {
    super.initState();

    // ✅ Cek hari ini langsung
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkHoliday(_selectedDate);
    });
  }

  bool _isUpcoming(EventManagement e) {
    final now = DateTime.now();
    return e.startDate.toLocal().isAfter(now); // ganti field kalau beda
  }

  bool _isPremiumDay(DateTime date) {
    final isWeekend =
        date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    final isHoliday = _holidayDates.contains(dateStr);
    return isWeekend || isHoliday;
  }

  Future<void> _checkHoliday(DateTime date) async {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    try {
      final repo = context.read<EventManagementRepository>();

      // ✅ Deteksi apakah user adalah customer atau staff
      final authState = context.read<AuthBloc>().state;
      final isStaff = authState is AuthAuthenticated;

      final result = await repo.checkHolidays(
        startDate: dateStr,
        endDate: dateStr,
        useCustomerToken: !isStaff, // ✅ customer pakai customer token
      );

      if (!mounted) return;
      setState(() {
        final premiumDates = List<String>.from(
          result['all_premium_dates'] ?? [],
        );
        if (premiumDates.contains(dateStr)) {
          _holidayDates.add(dateStr);
        } else {
          _holidayDates.remove(dateStr);
        }
      });
    } catch (e) {
      debugPrint('checkHoliday error: $e');
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final now = DateTime.now();
    final event = widget.event;

    // Boleh pilih hari ini atau setelah hari ini
    final firstDate = now;
    // Batas akhir: tanggal event berakhir
    final lastDate = event.endDate.toLocal();

    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(firstDate)
          ? firstDate
          : _selectedDate,
      firstDate: firstDate,
      lastDate: lastDate.isBefore(firstDate) ? firstDate : lastDate,
      helpText: 'Pilih tanggal kunjungan',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.orange,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final normalized = DateTime(picked.year, picked.month, picked.day);
      setState(() {
        _selectedDate = normalized;
      });

      // ✅ Cek apakah hari libur nasional
      await _checkHoliday(normalized);
    }
  }

  /// ✅ Check if promo is active for the given date
  bool _promoActive(EventManagement e, DateTime date) {
    if (!e.promoEnabled) return false;
    if (e.promoStartDate == null || e.promoEndDate == null) return false;
    // inclusive biar gak "mati" di jam pas batas
    return !date.isBefore(e.promoStartDate!) && !date.isAfter(e.promoEndDate!);
  }

  /// ✅ Get base price (saleEvents → fallback fields)
  int _regularBasePrice(EventManagement e, DateTime date) {
    final isWeekend = _isPremiumDay(date);
    final dayType = isWeekend ? 'weekend' : 'weekday';

    // 1) saleEvents
    if (e.saleEvents.isNotEmpty) {
      for (final se in e.saleEvents) {
        final t = se.ticketType.toUpperCase();
        final d = se.dayType.toLowerCase();
        if (t.contains('REGULAR') && d.contains(dayType) && se.price > 0) {
          return se.price;
        }
      }
    }

    // 2) fallback field
    final weekday = e.ticketPrice ?? 0;
    final weekend = e.weekendPrice ?? 0;
    return isWeekend
        ? (weekend > 0 ? weekend : weekday)
        : (weekday > 0 ? weekday : weekend);
  }

  /// ✅ Get effective price (promo = harga jadi/override)
  int _regularEffectivePrice(EventManagement e, DateTime date) {
    final today = DateUtils.dateOnly(date);

    // ✅ Cek price_schedule aktif duluan
    if (e.priceSchedules != null && e.priceSchedules!.isNotEmpty) {
      final activeSchedule = e.priceSchedules!.firstWhereOrNull(
        (s) =>
            s.isActive &&
            !today.isBefore(s.startDate) &&
            !today.isAfter(s.endDate),
      );
      if (activeSchedule != null) {
        // semua hari dalam schedule = premium
        return activeSchedule.weekendPrice ?? 0;
      }
    }

    // fallback: promo / normal
    final base = _regularBasePrice(e, date);
    if (_promoActive(e, date)) {
      final pNormal = e.promoPrice ?? 0;
      final pWeekend = e.promoWeekendPrice ?? 0;
      final promoFinal = _isPremiumDay(date)
          ? (pWeekend > 0 ? pWeekend : pNormal)
          : pNormal;
      if (promoFinal > 0) return promoFinal;
    }

    return base;
  }

  String _getDisplayPrice(EventManagement event) {
    final fmt = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    // ✅ Pakai helper yang sama dengan _effectivePrice
    final price = _regularEffectivePrice(event, _selectedDate);
    return fmt.format(price < 0 ? 0 : price);
  }

  Future<void> _openBookingForm(BuildContext context) async {
    final authState = context.read<AuthBloc>().state;
    final event = widget.event;

    // staff boleh cash? (role-based)
    final staffAllowCash = _canUseCash(authState);

    // event allow?
    final eventAllowCash = event.cashEnabled == true;
    final eventAllowMidtrans = event.midtransEnabled == true;

    // ✅ gabungan final permission
    final allowCash = staffAllowCash && eventAllowCash;
    final allowNonCash = eventAllowMidtrans;

    // ✅ kalau bukan staff -> paksa noncash, tapi tetap harus allowed di event
    PaymentChoice? choice;
    if (!staffAllowCash) {
      if (!allowNonCash) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '❌ Event ini tidak mengizinkan pembayaran non tunai.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      choice = PaymentChoice.nonCash;
    } else {
      choice = await showPaymentChoiceDialog(
        context,
        allowCash: allowCash,
        allowNonCash: allowNonCash,
      );
    }

    if (choice == null) return;

    // ✅ Ubah ke format API baru:
    // - TUNAI: status PAID, redirect_url null
    // - NON-TUNAI: status PAID, redirect_url null (jika ingin langsung lunas)
    // - MIDTRANS: status PENDING, redirect_url provided
    final method = (choice == PaymentChoice.cash) ? 'TUNAI' : 'MIDTRANS';

    if (!context.mounted) return;
    showDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => BlocProvider(
        create: (context) =>
            BookingBloc(bookingRepository: context.read<BookingRepository>()),
        child: BookingForm(
          event: widget.event,
          paymentMethod: method,
          initialDate: _selectedDate, // ✅ TAMBAH INI
          holidayDates: _holidayDates, // ✅ TAMBAH INI
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    // Determine day type label
    final isWeekendSelected = _isPremiumDay(_selectedDate);
    final today = DateUtils.dateOnly(_selectedDate);
    final hasActiveSchedule =
        (event.priceSchedules != null && event.priceSchedules!.isNotEmpty) &&
        event.priceSchedules!.any(
          (s) =>
              s.isActive &&
              !today.isBefore(s.startDate) &&
              !today.isAfter(s.endDate),
        );
    final isPremium = isWeekendSelected || hasActiveSchedule;
    final dayTypeLabel = hasActiveSchedule
        ? 'Harga Spesial'
        : (isWeekendSelected ? 'Weekend' : 'Weekday');
    final dayTypeColor = isPremium ? Colors.orange : Colors.blue;

    final titleSize = switch (device) {
      DeviceSize.mobileSmall => sizes.body,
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

    final gradientHeight = switch (device) {
      DeviceSize.mobileSmall => 110.0,
      DeviceSize.mobile => 120.0,
      DeviceSize.tablet => 115.0,
      DeviceSize.desktop => 125.0,
    };

    final padding = switch (device) {
      DeviceSize.mobileSmall => 8.0,
      DeviceSize.mobile => 12.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 16.0,
    };

    final bannerUrl =
        (event.bannerImage != null && event.bannerImage!.trim().isNotEmpty)
        ? event.bannerImage!.trim()
        : 'https://via.placeholder.com/800x450.png?text=Event';

    final isUpcoming = _isUpcoming(event);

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
              bannerUrl,
              key: ValueKey(
                bannerUrl,
              ), // ✅ cukup, karena URL berubah saat updatedAt berubah
              fit: BoxFit.cover,
              gaplessPlayback: true,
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
            Positioned(
              top: padding,
              left: padding,
              right: padding,
              child: LayoutBuilder(
                builder: (context, c) {
                  final maxW = c.maxWidth;
                  final leftMax = maxW * 0.52;
                  final rightMax = maxW * 0.44;

                  final priceChip = _InfoChip(text: _getDisplayPrice(event));

                  // ✅ Date selector chip
                  final dateChip = GestureDetector(
                    onTap: () => _selectDate(context),
                    child: _InfoChip(
                      text:
                          '${DateFormat('dd MMM', 'id_ID').format(_selectedDate)} ($dayTypeLabel)',
                      icon: Icons.calendar_today,
                      iconColor: dayTypeColor,
                    ),
                  );

                  final upcomingChip = _InfoChip(
                    text: "Akan Datang",
                    icon: Icons.schedule,
                    iconColor: Colors.lightBlueAccent,
                  );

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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              priceChip,
                              const SizedBox(height: 4),
                              dateChip,
                              if (isUpcoming) ...[
                                const SizedBox(height: 4),
                                upcomingChip,
                              ],
                            ],
                          ),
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
                      const Spacer(),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: rightMax),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            priceChip,
                            const SizedBox(height: 4),
                            dateChip,
                            if (isUpcoming) ...[
                              const SizedBox(height: 4),
                              upcomingChip,
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Positioned(
              bottom: padding,
              left: padding,
              right: padding,
              child: Column(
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
                    maxLines: device == DeviceSize.mobileSmall ? 1 : 2,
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
