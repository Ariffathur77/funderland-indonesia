// lib/screens/content/transaksi/riwayat_penjualan_content.dart
// ignore_for_file: file_names

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/screens/content/transaksi/sales_detail_screen.dart';
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:shimmer/shimmer.dart';

// ==========================
// WIB HELPERS
// ==========================
DateTime toWib(DateTime dt) {
  final utc = dt.isUtc ? dt : dt.toUtc();
  return utc.add(const Duration(hours: 7));
}

/// Format helper (WIB)
final DateFormat _fmtDateTimeWib = DateFormat('d MMM yyyy, HH:mm', 'id_ID');
final DateFormat _fmtDateOnlyWib = DateFormat('dd MMM yyyy', 'id_ID');
final DateFormat _fmtExportNowWib = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');
final DateFormat _fmtExportFileNameWib = DateFormat('yyyyMMdd_HHmm', 'id_ID');
final DateFormat _fmtDateTimeShortWib = DateFormat('dd/MM/yyyy HH:mm', 'id_ID');

// ==========================
// SEARCH FIELD (RESPONSIVE)
// ==========================
class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final Function(String) onSearchChanged;
  final bool isLoading;
  final String hintText;

  const _SearchField({
    required this.controller,
    required this.onSearchChanged,
    required this.isLoading,
    this.hintText = 'Cari kasir, telepon, atau event...',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final hintSize = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 12.5,
      DeviceSize.tablet => 13.0,
      DeviceSize.desktop => 13.0,
    };

    final textSize = switch (device) {
      DeviceSize.mobileSmall => 13.0,
      DeviceSize.mobile => 13.5,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 14.0,
    };

    final vPad = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 13.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 14.0,
    };

    final radius = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 12.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 14.0,
    };

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;

        return TextField(
          controller: controller,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: GoogleFonts.poppins(
              fontSize: hintSize,
              color: Colors.grey.shade500,
            ),
            prefixIcon: Icon(Icons.search, color: Colors.grey.shade600),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(radius),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(radius),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(radius),
              borderSide: BorderSide(
                color: theme.colorScheme.primary.withOpacity(0.35),
                width: 1.5,
              ),
            ),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: vPad,
            ),
            suffixIcon: isLoading
                ? Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  )
                : hasText
                ? IconButton(
                    icon: Icon(Icons.clear, color: Colors.grey.shade600),
                    onPressed: () {
                      controller.clear();
                      onSearchChanged('');
                    },
                  )
                : null,
          ),
          onChanged: onSearchChanged,
          enabled: true,
          autofocus: false,
          style: GoogleFonts.poppins(
            fontSize: textSize,
            color: Colors.grey.shade800,
          ),
        );
      },
    );
  }
}

// ==========================
// MAIN PAGE
// ==========================
class RiwayatPenjualanContent extends StatefulWidget {
  const RiwayatPenjualanContent({super.key});

  @override
  State<RiwayatPenjualanContent> createState() =>
      _RiwayatPenjualanContentState();
}

class _RiwayatPenjualanContentState extends State<RiwayatPenjualanContent>
    with SingleTickerProviderStateMixin {
  // data page aktif (yang ditampilkan)
  List<Transaction> _pageTransactions = [];

  // Tab controller untuk filter payment type
  late TabController _tabController;
  int _selectedTabIndex = 0; // 0=Tunai, 1=Non Tunai, 2=Midtrans

  DateTimeRange? selectedDateRange;
  String searchQuery = '';

  Timer? _searchDebounceTimer;
  bool _isSearchLoading = false;

  // Pagination state
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalCount = 0;
  int _pageSize = 20;

  // loading indicator kecil untuk pagination
  bool _isLoadingMore = false;

  late TextEditingController _searchController;
  bool _didInitialLoad = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();

    // Initialize TabController
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);

    // Default: last 30 days
    selectedDateRange = DateTimeRange(
      start: DateTime.now().subtract(const Duration(days: 30)),
      end: DateTime.now(),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_didInitialLoad) return;
      _didInitialLoad = true;
      _loadTransactionsWithFilters(forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  // ========== TAB CHANGE HANDLER ==========
  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    setState(() => _selectedTabIndex = _tabController.index);
  }

  // ========== PAYMENT TYPE CLASSIFIERS ==========
  // Kategori: Tunai (Cash)
  bool _isTunaiTx(Transaction t) {
    final pm = (t.paymentMethod ?? '').toString().trim().toUpperCase();
    return pm == 'TUNAI' || pm == 'CASH' || pm == 'KAS' ? true : false;
  }

  // Kategori: Non Tunai (Debit/EDC)
  bool _isNonTunaiTx(Transaction t) {
    final pm = (t.paymentMethod ?? '').toString().trim().toUpperCase();
    return pm == 'NON-TUNAI' ||
        pm == 'NON TUNAI' ||
        pm == 'DEBIT' ||
        pm == 'KARTU' ||
        pm.contains('EDC');
  }

  // Kategori: Midtrans (Online Payment)
  bool _isMidtransCategory(Transaction t) {
    // Gunakan existing _isMidtransTx method
    return _isMidtransTx(
      orderId: t.orderId,
      id: t.id,
      paymentMethod: t.paymentMethod,
    );
  }

  // Get filtered transactions based on selected tab
  List<Transaction> _getFilteredTransactions() {
    switch (_selectedTabIndex) {
      case 0: // Tunai
        return _pageTransactions.where((t) => _isTunaiTx(t)).toList();
      case 1: // Non Tunai
        return _pageTransactions.where((t) => _isNonTunaiTx(t)).toList();
      case 2: // Midtrans
        return _pageTransactions.where((t) => _isMidtransCategory(t)).toList();
      default:
        return _pageTransactions;
    }
  }

  // Get count for each category
  int _getTabCount(int tabIndex) {
    switch (tabIndex) {
      case 0:
        return _pageTransactions.where((t) => _isTunaiTx(t)).length;
      case 1:
        return _pageTransactions.where((t) => _isNonTunaiTx(t)).length;
      case 2:
        return _pageTransactions.where((t) => _isMidtransCategory(t)).length;
      default:
        return _pageTransactions.length;
    }
  }

  // ========== SAFE HELPERS ==========
  bool _isPaid(String status) {
    final s = status.toLowerCase().trim();
    return s == 'lunas' ||
        s == 'paid' ||
        s == 'sudah bayar' ||
        s == 'settlement' ||
        s == 'success';
  }

  DateTime _safeDate(dynamic dt) {
    if (dt is DateTime) return dt;
    // fallback kalau null / string aneh
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  String _safeStr(dynamic v, {String fallback = '-'}) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? fallback : s;
  }

  int _safeInt(dynamic v, {int fallback = 0}) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    final s = (v ?? '').toString().trim();
    return int.tryParse(s) ?? fallback;
  }

  String _displayCashierName(Transaction t) {
    String normalize(String v) {
      final s = v.trim();
      if (s.isEmpty) return '';
      final lc = s.toLowerCase();
      if (lc == 'null' || lc == '-') return '';
      if (lc == 'system/auto' || lc == 'system' || lc.startsWith('system/')) {
        return 'System';
      }
      final isShiftLabel =
          lc == 'kasir malam' ||
          lc == 'kasir siang' ||
          lc == 'kasir pagi' ||
          lc.startsWith('kasir ');
      if (isShiftLabel) return '';
      return s;
    }

    // ✅ Midtrans apapun channelnya => Biantika
    if (_isMidtransTx(
      orderId: t.orderId,
      id: t.id,
      paymentMethod: t.paymentMethod,
    )) {
      return 'Biantika';
    }

    final cashier = normalize(t.cashierName ?? '');
    if (cashier.isNotEmpty) return cashier;

    final scan = normalize(t.checkinCashierName ?? '');
    if (scan.isNotEmpty) return scan;

    return '-';
  }

  bool _isDesktopLike(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);
    return device == DeviceSize.desktop || device == DeviceSize.tablet;
  }

  bool _isAdmin(AuthState authState) {
    if (authState is! AuthAuthenticated) return false;
    final roleLower = authState.user.role.name.toLowerCase().trim();
    return roleLower == 'admin' || roleLower == 'administrator';
  }

  bool _canViewTransactions(AuthState authState) {
    if (authState is! AuthAuthenticated) return false;
    if (_isSuperAdmin(authState)) return true;
    if (_isAdmin(authState)) return true; // ✅ tambah ini
    if (_isKasir(authState)) return true;
    return false;
  }

  bool _isKasir(AuthState authState) {
    if (authState is! AuthAuthenticated) return false;
    final roleLower = authState.user.role.name.toLowerCase().trim();
    return roleLower == 'kasir' ||
        roleLower == 'cashier' ||
        roleLower == 'karyawan kasir' ||
        roleLower == 'staff kasir';
  }

  bool _isSuperAdmin(AuthState authState) {
    if (authState is! AuthAuthenticated) return false;
    final roleLower = authState.user.role.name.toLowerCase().trim();
    return roleLower == 'super admin' ||
        roleLower == 'superadmin' ||
        roleLower == 'super-admin';
  }

  String _getPermissionErrorMessage(AuthState authState) {
    if (authState is! AuthAuthenticated) {
      return 'Sesi login sudah habis. Silakan login ulang.';
    }
    final roleName = authState.user.role.name;
    return 'Role "$roleName" tidak memiliki izin untuk mengakses riwayat penjualan. '
        'Hanya Kasir & Super Admin yang dapat mengakses transaksi.';
  }

  bool _isMidtransTx({
    required String? orderId,
    required dynamic id,
    required String? paymentMethod,
  }) {
    final oid = (orderId ?? '').toString().trim().toUpperCase();
    final pid = (id ?? '').toString().trim().toLowerCase();
    final pm = (paymentMethod ?? '').toString().trim().toUpperCase();

    // ✅ flag booking (tapi jangan langsung true dulu)
    final isBookingId =
        oid.startsWith('FN-ORDER-') || pid.startsWith('booking-');
    if (!isBookingId) return false;

    // ✅ EXCLUDE POS/CASH
    final isCashLike =
        pm == 'TUNAI' ||
        pm == 'CASH' ||
        pm == 'NON-TUNAI' ||
        pm == 'NON TUNAI' ||
        pm == 'DEBIT' ||
        pm == 'KARTU' ||
        pm.contains('EDC');

    if (isCashLike) return false;

    // ✅ MIDTRANS CHANNELS (boleh kamu tambah sesuai data kamu)
    final isMidtransChannel =
        pm.contains('QRIS') ||
        pm.contains('GOPAY') ||
        pm.contains('GO-PAY') ||
        pm.contains('CREDIT') ||
        pm.contains('CARD') ||
        pm.contains('VA') ||
        pm.contains('VIRTUAL') ||
        pm.contains('BANK') ||
        pm.contains('TRANSFER') ||
        pm.contains('SHOPEE') ||
        pm.contains('DANA') ||
        pm.contains('OVO') ||
        pm.contains('LINKAJA') ||
        pm.contains('ALFAMART') ||
        pm.contains('INDOMARET') ||
        pm.contains('MIDTRANS') ||
        pm.contains('SNAP');

    return isMidtransChannel;
  }

  void _showSnackSafe(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: backgroundColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
    });
  }

  void _searchTransactions(String query) {
    searchQuery = query;
    _searchDebounceTimer?.cancel();
    setState(() => _isSearchLoading = true);

    _searchDebounceTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _applyFilters();
    });
  }

  void _applyFilters() {
    final query = searchQuery.trim();

    // minimal 2 char biar ga spam request
    if (query.isNotEmpty && query.length < 2) {
      if (mounted) setState(() => _isSearchLoading = false);
      return;
    }

    _loadTransactionsWithFilters(
      searchQuery: query.isEmpty ? null : query,
      dateRange: selectedDateRange,
      page: 1,
      forceRefresh: true,
    );
  }

  void _loadTransactionsWithFilters({
    String? searchQuery,
    DateTimeRange? dateRange,
    int page = 1,
    bool forceRefresh = false,
  }) {
    final authState = context.read<AuthBloc>().state;

    if (!_canViewTransactions(authState)) {
      setState(() {
        _isSearchLoading = false;
        _isLoadingMore = false;
      });
      _showSnackSafe(
        _getPermissionErrorMessage(authState),
        backgroundColor: Colors.red.shade700,
      );
      return;
    }

    String? currentUserName;
    String? currentUserPhone;
    int? locationId;

    if (authState is AuthAuthenticated) {
      if (_isKasir(authState)) {
        // ✅ PENTING:
        // API kamu cashier_name = "wepi/tutu/egi" (username), BUKAN full name.
        // Jadi kirim username biar filter kasir bener.
        // Hanya tampilkan transaksi yang dilakukan oleh kasir ini saja
        currentUserName = (authState.user.username);
        currentUserPhone = authState.user.phone;
        locationId = authState.user.currentLocationId;
      } else if (_isSuperAdmin(authState)) {
        locationId = null;
        currentUserName = null;
        currentUserPhone = null;
      } else if (_isAdmin(authState)) {
        // ✅ Admin: lihat transaksi di lokasi dia
        locationId = authState.user.currentLocationId;
        currentUserName = null;
        currentUserPhone = null;
      } else {
        locationId = null;
        currentUserName = null;
        currentUserPhone = null;
      }
    }

    // ✅ saat pindah page, jangan reset UI jadi shimmer full
    if (page != _currentPage) {
      setState(() => _isLoadingMore = true);
    }

    context.read<SalesHistoryBloc>().add(
      LoadSalesHistory(
        mode: SalesHistoryMode.paid, // ✅ Riwayat Penjualan: PAID
        currentUserName: currentUserName,
        currentUserPhone: currentUserPhone,
        searchQuery: searchQuery,
        startDate: dateRange?.start,
        endDate: dateRange?.end,
        locationId: locationId,
        page: page,
        pageSize: _pageSize,
        forceRefresh: forceRefresh,
      ),
    );
  }

  void _loadNextPage() {
    if (_currentPage < _totalPages && !_isLoadingMore) {
      _loadTransactionsWithFilters(
        searchQuery: searchQuery.trim().isEmpty ? null : searchQuery.trim(),
        dateRange: selectedDateRange,
        page: _currentPage + 1,
        forceRefresh: false,
      );
    }
  }

  void _loadPreviousPage() {
    if (_currentPage > 1 && !_isLoadingMore) {
      _loadTransactionsWithFilters(
        searchQuery: searchQuery.trim().isEmpty ? null : searchQuery.trim(),
        dateRange: selectedDateRange,
        page: _currentPage - 1,
        forceRefresh: false,
      );
    }
  }

  void _goToPage(int page) {
    if (page >= 1 &&
        page <= _totalPages &&
        page != _currentPage &&
        !_isLoadingMore) {
      _loadTransactionsWithFilters(
        searchQuery: searchQuery.trim().isEmpty ? null : searchQuery.trim(),
        dateRange: selectedDateRange,
        page: page,
        forceRefresh: false,
      );
    }
  }

  // ==========================
  // FIX EXPORT: WEB download, Mobile share
  // ==========================
  Future<void> _saveOrShareBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String shareText,
  }) async {
    if (kIsWeb) {
      // FileSaver butuh: name (tanpa ext), ext (tanpa titik), mimeType
      final dot = fileName.lastIndexOf('.');
      final nameOnly = dot > 0 ? fileName.substring(0, dot) : fileName;
      final ext = dot > 0 ? fileName.substring(dot + 1) : '';

      await FileSaver.instance.saveFile(
        name: nameOnly,
        bytes: bytes,
        ext: ext,
        mimeType: MimeType.custom,
        customMimeType: mimeType,
      );
      return;
    }

    await Share.shareXFiles([
      XFile.fromData(bytes, name: fileName, mimeType: mimeType),
    ], text: shareText);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final horizontalPad = switch (device) {
      DeviceSize.mobileSmall => 14.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.tablet => 24.0,
      DeviceSize.desktop => 36.0,
    };

    final verticalPad = switch (device) {
      DeviceSize.mobileSmall => 14.0,
      DeviceSize.mobile => 16.0,
      DeviceSize.tablet => 16.0,
      DeviceSize.desktop => 18.0,
    };

    final padding = EdgeInsets.symmetric(
      vertical: verticalPad,
      horizontal: horizontalPad,
    );

    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (!mounted) return;

        if (state is SalesHistoryError) {
          setState(() {
            _isSearchLoading = false;
            _isLoadingMore = false;
          });
          _showSnackSafe(
            'Error: ${state.message}',
            backgroundColor: Colors.red.shade700,
          );
          return;
        }

        if (state is SalesHistoryLoaded) {
          setState(() {
            _isSearchLoading = false;
            _isLoadingMore = state.isLoadingMore;

            _currentPage = state.currentPage;
            _totalPages = state.totalPages;
            _totalCount = state.totalCount; // total dari server (semua)
            _pageSize = state.pageSize;

            _pageTransactions = List.of(state.transactions);

            // ✅ PAID screen: sort by TANGGAL TRANSAKSI (terbaru dulu)
            _pageTransactions.sort(
              (a, b) => toWib(
                _safeDate(b.transactionDate),
              ).compareTo(toWib(_safeDate(a.transactionDate))),
            );
          });
        }
      },
      child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
        builder: (context, state) {
          final bool showFullLoading =
              (state is SalesHistoryLoading) && _pageTransactions.isEmpty;

          if (showFullLoading) {
            return _isDesktopLike(context)
                ? _buildDesktopLoadingState(context)
                : _buildMobileLoadingState(context);
          }

          final isDesktop = _isDesktopLike(context);

          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary.withOpacity(0.06),
                  Colors.white,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: padding,
                  child: isDesktop
                      ? _buildHeaderDesktop(context)
                      : _buildHeaderMobile(context),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      _loadTransactionsWithFilters(
                        searchQuery: searchQuery.trim().isEmpty
                            ? null
                            : searchQuery.trim(),
                        dateRange: selectedDateRange,
                        page: 1,
                        forceRefresh: true,
                      );
                    },
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.only(
                        left: padding.left,
                        right: padding.right,
                        bottom: 24,
                      ),
                      child: Column(
                        children: [
                          _buildToolbarCard(isDesktop: isDesktop),
                          const SizedBox(height: 14),
                          _buildMainCard(isDesktop: isDesktop),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==========================
  // HEADER
  // ==========================
  Widget _buildHeaderDesktop(BuildContext context) {
    final theme = Theme.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final titleSize = switch (device) {
      DeviceSize.tablet => 22.0,
      DeviceSize.desktop => 26.0,
      _ => 24.0,
    };

    final subtitleSize = switch (device) {
      DeviceSize.tablet => 12.5,
      DeviceSize.desktop => 13.0,
      _ => 13.0,
    };

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Histori Penjualan',
                style: GoogleFonts.poppins(
                  fontSize: titleSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Pantau transaksi, filter periode, cari data, dan export laporan.',
                style: GoogleFonts.poppins(
                  fontSize: subtitleSize,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _ExportButton(onTap: () => _showExportDialog(context)),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                '$_totalCount transaksi',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderMobile(BuildContext context) {
    final theme = Theme.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final titleSize = switch (device) {
      DeviceSize.mobileSmall => 18.0,
      DeviceSize.mobile => 20.0,
      _ => 20.0,
    };

    return Row(
      children: [
        Expanded(
          child: Text(
            'Histori Penjualan',
            style: GoogleFonts.poppins(
              fontSize: titleSize,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        IconButton(
          onPressed: () => _showExportDialog(context),
          icon: Icon(
            Icons.download_for_offline_outlined,
            color: theme.colorScheme.primary,
          ),
          tooltip: 'Export',
        ),
      ],
    );
  }

  // ==========================
  // TOOLBAR
  // ==========================
  Widget _buildToolbarCard({required bool isDesktop}) {
    final device = ResponsiveHelper.deviceSize(context);

    final pad = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 12.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 14.0,
    };

    final rangeText = selectedDateRange == null
        ? '30 hari terakhir'
        : '${_fmtDateOnlyWib.format(toWib(selectedDateRange!.start))}  —  ${_fmtDateOnlyWib.format(toWib(selectedDateRange!.end))}';

    final searchMaxWidth = switch (device) {
      DeviceSize.tablet => 320.0,
      DeviceSize.desktop => 380.0,
      _ => double.infinity,
    };

    final authState = context.read<AuthBloc>().state;
    final isKasirUser = _isKasir(authState);
    final searchHint = isKasirUser
        ? 'Cari telepon customer atau event...'
        : 'Cari kasir, telepon, atau event...';

    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: isDesktop
          ? LayoutBuilder(
              builder: (context, c) {
                final bool narrow = c.maxWidth < 860;

                final search = ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: searchMaxWidth,
                    minWidth: narrow ? 220 : 260,
                  ),
                  child: _SearchField(
                    controller: _searchController,
                    onSearchChanged: _searchTransactions,
                    isLoading: _isSearchLoading,
                    hintText: searchHint,
                  ),
                );

                final resetBtn = _MiniActionButton(
                  icon: Icons.refresh,
                  label: 'Reset',
                  onTap: () {
                    setState(() {
                      // Reset to last 30 days
                      selectedDateRange = DateTimeRange(
                        start: DateTime.now().subtract(
                          const Duration(days: 30),
                        ),
                        end: DateTime.now(),
                      );
                      searchQuery = '';
                      _searchController.clear();
                    });
                    _loadTransactionsWithFilters(page: 1, forceRefresh: true);
                  },
                );

                if (narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildRangePickerTile(rangeText),
                      const SizedBox(height: 12),
                      search,
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _MiniActionButton(
                          icon: Icons.refresh,
                          label: 'Reset',
                          onTap: () {
                            setState(() {
                              // Reset to last 30 days
                              selectedDateRange = DateTimeRange(
                                start: DateTime.now().subtract(
                                  const Duration(days: 30),
                                ),
                                end: DateTime.now(),
                              );
                              searchQuery = '';
                              _searchController.clear();
                            });
                            _loadTransactionsWithFilters(
                              page: 1,
                              forceRefresh: true,
                            );
                          },
                        ),
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: _buildRangePickerTile(rangeText)),
                    const SizedBox(width: 12),
                    search,
                    const SizedBox(width: 12),
                    resetBtn,
                  ],
                );
              },
            )
          : Column(
              children: [
                _buildRangePickerTile(rangeText),
                const SizedBox(height: 12),
                _SearchField(
                  controller: _searchController,
                  onSearchChanged: _searchTransactions,
                  isLoading: _isSearchLoading,
                  hintText: searchHint,
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: _MiniActionButton(
                    icon: Icons.refresh,
                    label: 'Reset',
                    onTap: () {
                      setState(() {
                        // Reset to last 30 days
                        selectedDateRange = DateTimeRange(
                          start: DateTime.now().subtract(
                            const Duration(days: 30),
                          ),
                          end: DateTime.now(),
                        );
                        searchQuery = '';
                        _searchController.clear();
                      });
                      _loadTransactionsWithFilters(page: 1, forceRefresh: true);
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildRangePickerTile(String rangeText) {
    final theme = Theme.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final titleSize = switch (device) {
      DeviceSize.mobileSmall => 11.5,
      DeviceSize.mobile => 12.0,
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.0,
    };

    final valueSize = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 12.5,
      DeviceSize.tablet => 13.0,
      DeviceSize.desktop => 13.0,
    };

    final padV = switch (device) {
      DeviceSize.mobileSmall => 10.0,
      DeviceSize.mobile => 11.0,
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.0,
    };

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        // Set initial date range to last 30 days or current selection
        final initialRange =
            selectedDateRange ??
            DateTimeRange(
              start: DateTime.now().subtract(const Duration(days: 30)),
              end: DateTime.now(),
            );

        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 30)),
          initialDateRange: initialRange,
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: Theme.of(
                  context,
                ).colorScheme.copyWith(primary: theme.colorScheme.primary),
              ),
              child: child!,
            );
          },
        );

        if (!mounted) return;

        if (picked != null) {
          // Additional validation: ensure max 30 days
          final daysDiff = picked.end.difference(picked.start).inDays;
          DateTimeRange finalRange = picked;

          if (daysDiff > 30) {
            // Adjust to max 30 days
            finalRange = DateTimeRange(
              start: picked.start,
              end: picked.start.add(const Duration(days: 30)),
            );
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  'Periode maksimal adalah 30 hari. Tanggal akhir disesuaikan.',
                ),
                backgroundColor: Colors.orange.shade700,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          setState(() => selectedDateRange = finalRange);
          _loadTransactionsWithFilters(
            searchQuery: searchQuery.trim().isEmpty ? null : searchQuery.trim(),
            dateRange: finalRange,
            page: 1,
            forceRefresh: true,
          );
        }
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: padV),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: theme.colorScheme.primary.withOpacity(0.12),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today,
              size: 18,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Periode',
                    style: GoogleFonts.poppins(
                      fontSize: titleSize,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rangeText,
                    style: GoogleFonts.poppins(
                      fontSize: valueSize,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.chevron_right, color: Colors.grey.shade700),
          ],
        ),
      ),
    );
  }

  // ==========================
  // MAIN CARD
  // ==========================
  Widget _buildMainCard({required bool isDesktop}) {
    final device = ResponsiveHelper.deviceSize(context);

    final headerPad = switch (device) {
      DeviceSize.mobileSmall => const EdgeInsets.fromLTRB(14, 12, 14, 12),
      DeviceSize.mobile => const EdgeInsets.fromLTRB(16, 12, 16, 12),
      DeviceSize.tablet => const EdgeInsets.fromLTRB(16, 14, 16, 14),
      DeviceSize.desktop => const EdgeInsets.fromLTRB(16, 14, 16, 14),
    };

    final titleSize = switch (device) {
      DeviceSize.mobileSmall => 12.5,
      DeviceSize.mobile => 13.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 14.0,
    };

    final countSize = switch (device) {
      DeviceSize.mobileSmall => 11.0,
      DeviceSize.mobile => 11.5,
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.0,
    };

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: headerPad,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 18,
                  color: Colors.grey.shade800,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Daftar Transaksi',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: titleSize,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Text(
                    '$_totalCount data',
                    style: GoogleFonts.poppins(
                      fontSize: countSize,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // ========== TAB BAR ==========
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              labelColor: Colors.white,
              unselectedLabelColor: Colors.grey.shade700,
              labelStyle: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
              unselectedLabelStyle: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
                fontSize: 12.5,
              ),
              dividerColor: Colors.transparent,
              tabs: [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.money, size: 16),
                      const SizedBox(width: 6),
                      Text('Tunai (${_getTabCount(0)})'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.credit_card, size: 16),
                      const SizedBox(width: 6),
                      Text('Non Tunai (${_getTabCount(1)})'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.phone_android, size: 16),
                      const SizedBox(width: 6),
                      Text('Midtrans (${_getTabCount(2)})'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_getFilteredTransactions().isEmpty)
            _buildEmptyElegant()
          else
            Column(
              children: [
                isDesktop
                    ? _buildDesktopTableLikeScreenshot(
                        _getFilteredTransactions(),
                      )
                    : _buildMobileList(_getFilteredTransactions()),
                _buildPaginationControls(),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildMobileList(List<Transaction> txs) {
    final device = ResponsiveHelper.deviceSize(context);

    final pad = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 14.0,
      _ => 14.0,
    };

    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: txs
            .map(
              (t) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _TransactionCard(
                  transaction: t,
                  onTap: () => _openDetail(t),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  void _openDetail(Transaction t) {
    final idStr = (t.id).toString().trim(); // contoh: booking-83 / 83
    final orderStr = (t.orderId ?? '').toString().trim(); // FN-ORDER-XXXX

    String salesId;
    if (idStr.toLowerCase().startsWith('booking-')) {
      salesId = idStr;
    } else if (orderStr.isNotEmpty) {
      salesId = orderStr;
    } else {
      salesId = idStr;
    }

    debugPrint(
      '[Riwayat] openDetail orderId=$orderStr id=$idStr -> salesId=$salesId',
    );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SalesDetailScreen(salesId: salesId)),
    );
  }

  Widget _buildEmptyElegant() {
    final theme = Theme.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final iconBox = switch (device) {
      DeviceSize.mobileSmall => 72.0,
      DeviceSize.mobile => 78.0,
      DeviceSize.tablet => 86.0,
      DeviceSize.desktop => 86.0,
    };

    final titleSize = switch (device) {
      DeviceSize.mobileSmall => 14.5,
      DeviceSize.mobile => 15.5,
      _ => 16.0,
    };

    final subtitleSize = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 12.5,
      _ => 13.0,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 18),
      child: Column(
        children: [
          Container(
            width: iconBox,
            height: iconBox,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.07),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: theme.colorScheme.primary.withOpacity(0.12),
              ),
            ),
            child: Icon(
              Icons.inbox_outlined,
              size: iconBox * 0.44,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Belum ada transaksi',
            style: GoogleFonts.poppins(
              fontSize: titleSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Coba ubah periode atau kata kunci pencarian.',
            style: GoogleFonts.poppins(
              fontSize: subtitleSize,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ==========================
  // PAGINATION UI (SIMPLE SEQUENTIAL)
  // ==========================
  Widget _buildPaginationControls() {
    final theme = Theme.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final textSize = switch (device) {
      DeviceSize.mobileSmall => 11.0,
      DeviceSize.mobile => 11.5,
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.0,
    };

    if (_totalCount == 0) return const SizedBox.shrink();

    final hasItems = _pageTransactions.isNotEmpty;
    final startItem = hasItems ? (((_currentPage - 1) * _pageSize) + 1) : 0;
    final endItem = hasItems ? (startItem + _pageTransactions.length - 1) : 0;

    final showingText = hasItems
        ? 'Menampilkan $startItem-$endItem dari $_totalCount'
        : 'Menampilkan 0 dari $_totalCount';

    // Build page buttons with sliding window and ellipsis
    List<Widget> buildPageButtons() {
      final buttons = <Widget>[];
      const maxVisiblePages = 5; // Show 5 pages around current page

      if (_totalPages <= maxVisiblePages) {
        // Show all pages if total is small
        for (int p = 1; p <= _totalPages; p++) {
          buttons.add(_buildPageButton(p, textSize));
        }
        return buttons;
      }

      // Calculate start and end for sliding window
      int startPage = _currentPage - (maxVisiblePages ~/ 2);
      int endPage = _currentPage + (maxVisiblePages ~/ 2);

      // Adjust if at edges
      if (startPage < 1) {
        startPage = 1;
        endPage = maxVisiblePages;
      }
      if (endPage > _totalPages) {
        endPage = _totalPages;
        startPage = _totalPages - maxVisiblePages + 1;
      }

      // Add first page and ellipsis if needed
      if (startPage > 1) {
        buttons.add(_buildPageButton(1, textSize));
        if (startPage > 2) {
          // Ellipsis
          buttons.add(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  '...',
                  style: GoogleFonts.poppins(
                    fontSize: textSize,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade500,
                  ),
                ),
              ),
            ),
          );
        }
      }

      // Add pages in range
      for (int p = startPage; p <= endPage; p++) {
        buttons.add(_buildPageButton(p, textSize));
      }

      // Add ellipsis and last page if needed
      if (endPage < _totalPages) {
        if (endPage < _totalPages - 1) {
          // Ellipsis
          buttons.add(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  '...',
                  style: GoogleFonts.poppins(
                    fontSize: textSize,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade500,
                  ),
                ),
              ),
            ),
          );
        }
        buttons.add(_buildPageButton(_totalPages, textSize));
      }

      return buttons;
    }

    Widget navButton({
      required IconData icon,
      required bool enabled,
      required VoidCallback onTap,
      String? tooltip,
    }) {
      return Tooltip(
        message: tooltip ?? '',
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: (_isLoadingMore || !enabled) ? null : onTap,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: enabled ? theme.colorScheme.primary : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 18,
              color: enabled ? Colors.white : Colors.grey.shade400,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
        border: Border(
          top: BorderSide(color: Colors.grey.shade200),
          left: BorderSide(color: Colors.grey.shade200),
          right: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              showingText,
              style: GoogleFonts.poppins(
                fontSize: textSize,
                color: Colors.grey.shade600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          // Navigation buttons
          navButton(
            icon: Icons.chevron_left,
            enabled: _currentPage > 1,
            onTap: _loadPreviousPage,
            tooltip: 'Sebelumnya',
          ),
          const SizedBox(width: 8),
          // Page numbers: 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
          Wrap(spacing: 4, children: buildPageButtons()),
          const SizedBox(width: 8),
          navButton(
            icon: Icons.chevron_right,
            enabled: _currentPage < _totalPages,
            onTap: _loadNextPage,
            tooltip: 'Selanjutnya',
          ),
          if (_isLoadingMore)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Helper: Build a single page button
  Widget _buildPageButton(int page, double textSize) {
    final theme = Theme.of(context);
    final isActive = page == _currentPage;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: (_isLoadingMore || isActive) ? null : () => _goToPage(page),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isActive ? theme.colorScheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isActive
                  ? theme.colorScheme.primary
                  : Colors.grey.shade300,
            ),
          ),
          child: Text(
            '$page',
            style: GoogleFonts.poppins(
              fontSize: textSize,
              fontWeight: FontWeight.w600,
              color: isActive ? Colors.white : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================
  // DESKTOP/TABLET TABLE (PAID)
  // ==========================
  Widget _buildDesktopTableLikeScreenshot(List<Transaction> txs) {
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final device = ResponsiveHelper.deviceSize(context);

    final cellHPad = switch (device) {
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 14.0,
      _ => 14.0,
    };

    final cellVPad = switch (device) {
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 14.0,
      _ => 14.0,
    };

    final headerSize = switch (device) {
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.5,
      _ => 12.5,
    };

    final cellSize = switch (device) {
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.5,
      _ => 12.5,
    };

    const wDate = 1.6;
    const wPayment = 1.3;
    const wCashier = 1.1;
    const wTotal = 1.0;
    const wStatus = 1.5;
    const wAction = 0.5;

    Widget headerCell(
      String text, {
      required int flex,
      Alignment align = Alignment.centerLeft,
      bool highlight = false,
    }) {
      return Expanded(
        flex: flex,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: cellHPad,
            vertical: cellVPad,
          ),
          alignment: align,
          decoration: BoxDecoration(
            color: highlight ? Colors.grey.shade50 : Colors.transparent,
          ),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: headerSize,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade800,
            ),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  children: [
                    headerCell('Tanggal Transaksi', flex: (wDate * 10).toInt()),
                    headerCell(
                      'Metode Pembayaran',
                      flex: (wPayment * 10).toInt(),
                    ),
                    headerCell(
                      'Kasir',
                      flex: (wCashier * 10).toInt(),
                      highlight: true,
                    ),
                    headerCell(
                      'Grand Total',
                      flex: (wTotal * 10).toInt(),
                      align: Alignment.centerRight,
                    ),
                    headerCell('Status', flex: (wStatus * 10).toInt()),
                    headerCell(
                      'Aksi',
                      flex: (wAction * 10).toInt(),
                      align: Alignment.center,
                    ),
                  ],
                ),
                Container(height: 1, color: Colors.grey.shade200),
              ],
            ),
          ),
          ...txs.asMap().entries.map((entry) {
            final i = entry.key;
            final t = entry.value;
            final paid = _isPaid(_safeStr(t.paymentStatus));
            final total = _safeInt(t.grandTotal);
            final wibDate = toWib(_safeDate(t.transactionDate));

            return _HoverRow(
              index: i,
              onTap: () => _openDetail(t),
              child: Container(
                color: Colors.white,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _cell(
                          _fmtDateTimeWib.format(wibDate),
                          flex: (wDate * 10).toInt(),
                          hPad: cellHPad,
                          vPad: cellVPad,
                          fontSize: cellSize,
                        ),
                        _cell(
                          _safeStr(t.paymentMethod, fallback: '-'),
                          flex: (wPayment * 10).toInt(),
                          hPad: cellHPad,
                          vPad: cellVPad,
                          fontSize: cellSize,
                        ),
                        _cell(
                          _displayCashierName(t),
                          flex: (wCashier * 10).toInt(),
                          highlight: true,
                          hPad: cellHPad,
                          vPad: cellVPad,
                          fontSize: cellSize,
                        ),
                        _cell(
                          currency.format(total),
                          flex: (wTotal * 10).toInt(),
                          align: Alignment.centerRight,
                          bold: true,
                          strike: !paid,
                          hPad: cellHPad,
                          vPad: cellVPad,
                          fontSize: cellSize,
                        ),
                        Expanded(
                          flex: (wStatus * 10).toInt(),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: cellHPad,
                              vertical: (cellVPad - 2).clamp(10, 14),
                            ),
                            alignment: Alignment.centerLeft,
                            child: _StatusBadge(
                              status: _safeStr(t.paymentStatus),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: (wAction * 10).toInt(),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              vertical: cellVPad - 2,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.remove_red_eye_outlined,
                              size: 18,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Container(height: 1, color: Colors.grey.shade200),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _cell(
    String text, {
    required int flex,
    Alignment align = Alignment.centerLeft,
    bool bold = false,
    bool strike = false,
    bool highlight = false,
    double hPad = 14,
    double vPad = 14,
    double fontSize = 12.5,
  }) {
    return Expanded(
      flex: flex,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
        alignment: align,
        decoration: BoxDecoration(
          color: highlight ? Colors.grey.shade50 : Colors.transparent,
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: fontSize,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: Colors.grey.shade900,
            decoration: strike ? TextDecoration.lineThrough : null,
            decorationColor: Colors.red,
            decorationThickness: 2,
          ),
        ),
      ),
    );
  }

  // ==========================
  // EXPORT DIALOG + EXPORT
  // ==========================
  void _showExportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Export Data Penjualan",
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        content: Text(
          "Pilih format file yang ingin di-export:",
          style: GoogleFonts.poppins(),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                label: Text(
                  "PDF",
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _exportToPDF();
                },
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                icon: const Icon(Icons.table_chart, color: Colors.white),
                label: Text(
                  "Excel",
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _exportToExcel();
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text("Batal", style: GoogleFonts.poppins()),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportToPDF() async {
    try {
      final pdf = pw.Document();
      final currency = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      );

      final nowWib = toWib(DateTime.now());
      final fileName =
          'laporan_penjualan_${_fmtExportFileNameWib.format(nowWib)}.pdf';

      // header
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Laporan Penjualan Tiket',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Text(
                  'Tanggal Export (WIB): ${_fmtExportNowWib.format(nowWib)}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                pw.Text(
                  'Total Transaksi (semua filter): $_totalCount',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                pw.Text(
                  'Page aktif: $_currentPage/$_totalPages',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                if (selectedDateRange != null) ...[
                  pw.Text(
                    'Periode: ${DateFormat('dd/MM/yyyy').format(toWib(selectedDateRange!.start))} - '
                    '${DateFormat('dd/MM/yyyy').format(toWib(selectedDateRange!.end))}',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                ],
                pw.SizedBox(height: 18),
              ],
            );
          },
        ),
      );

      // table (export page aktif)
      final headers = [
        'No',
        'Tanggal (WIB)',
        'Metode Pembayaran',
        'Kasir',
        'Total',
        'Status',
        'Order ID',
      ];
      final data = _pageTransactions.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final t = entry.value;
        final wibDate = toWib(_safeDate(t.transactionDate));

        return [
          index.toString(),
          _fmtDateTimeShortWib.format(wibDate),
          _safeStr(t.paymentMethod, fallback: '-'),
          _displayCashierName(t),
          currency.format(_safeInt(t.grandTotal)),
          _safeStr(t.paymentStatus, fallback: '-'),
          (t.orderId ?? t.id).toString(),
        ];
      }).toList();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Table.fromTextArray(
              headers: headers,
              data: data,
              border: pw.TableBorder.all(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey300,
              ),
              cellHeight: 25,
              cellAlignments: {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.center,
                5: pw.Alignment.centerLeft,
              },
            );
          },
        ),
      );

      final bytes = await pdf.save();

      await _saveOrShareBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: 'application/pdf',
        shareText: 'Laporan Penjualan Tiket (WIB)',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kIsWeb
                ? '✅ PDF berhasil di-download (Web)'
                : '✅ PDF berhasil di-export',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal export PDF: $e')));
    }
  }

  Future<void> _exportToExcel() async {
    try {
      final csvData = StringBuffer();
      csvData.writeln(
        'No,Tanggal Transaksi (WIB),Metode Pembayaran,Kasir,Total Pembayaran,Status Pembayaran,Order ID',
      );

      for (var i = 0; i < _pageTransactions.length; i++) {
        final t = _pageTransactions[i];
        final total = _safeInt(t.grandTotal);
        final wibDate = toWib(_safeDate(t.transactionDate));

        final row = [
          (i + 1).toString(),
          _fmtDateTimeShortWib.format(wibDate),
          _safeStr(t.paymentMethod, fallback: '-'),
          _displayCashierName(t),
          total.toString(),
          _safeStr(t.paymentStatus, fallback: '-'),
          (t.orderId ?? t.id).toString(),
        ];

        csvData.writeln(
          row
              .map((cell) => '"${(cell).toString().replaceAll('"', '""')}"')
              .join(','),
        );
      }

      final nowWib = toWib(DateTime.now());
      final fileName =
          'laporan_penjualan_${_fmtExportFileNameWib.format(nowWib)}.csv';
      final bytes = Uint8List.fromList(utf8.encode(csvData.toString()));

      await _saveOrShareBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: 'text/csv',
        shareText: 'Laporan Penjualan Tiket (WIB)',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kIsWeb
                ? '✅ CSV berhasil di-download (Web)'
                : '✅ CSV berhasil di-export',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal export Excel: $e')));
    }
  }

  // ==========================
  // LOADING STATES
  // ==========================
  Widget _buildDesktopLoadingState(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);

    final outerPad = switch (device) {
      DeviceSize.tablet => 18.0,
      DeviceSize.desktop => 24.0,
      _ => 24.0,
    };

    final rowVPad = switch (device) {
      DeviceSize.tablet => 9.0,
      DeviceSize.desktop => 10.0,
      _ => 10.0,
    };

    final barH = switch (device) {
      DeviceSize.tablet => 13.0,
      DeviceSize.desktop => 14.0,
      _ => 14.0,
    };

    return Shimmer.fromColors(
      baseColor: ShimmerWidgets.baseColor,
      highlightColor: ShimmerWidgets.highlightColor,
      child: Padding(
        padding: EdgeInsets.all(outerPad),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: List.generate(
              8,
              (i) => Padding(
                padding: EdgeInsets.symmetric(vertical: rowVPad),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Container(
                        height: barH,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Container(
                        height: barH,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Container(
                        height: barH,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Container(
                        height: barH,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLoadingState(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);

    final pad = switch (device) {
      DeviceSize.mobileSmall => 14.0,
      DeviceSize.mobile => 16.0,
      _ => 18.0,
    };

    final itemH = switch (device) {
      DeviceSize.mobileSmall => 78.0,
      DeviceSize.mobile => 84.0,
      _ => 88.0,
    };

    return ListView.separated(
      padding: EdgeInsets.all(pad),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        return Shimmer.fromColors(
          baseColor: ShimmerWidgets.baseColor,
          highlightColor: ShimmerWidgets.highlightColor,
          child: Container(
            height: itemH,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
          ),
        );
      },
    );
  }
}

// ==========================
// Hover row widget (desktop)
// ==========================
class _HoverRow extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final int index;

  const _HoverRow({
    required this.child,
    required this.onTap,
    required this.index,
  });

  @override
  State<_HoverRow> createState() => _HoverRowState();
}

class _HoverRowState extends State<_HoverRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final bg = _hover ? Colors.grey.shade50 : Colors.white;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          color: bg,
          child: widget.child,
        ),
      ),
    );
  }
}

// ==========================
// Small UI components
// ==========================
class _ExportButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ExportButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final padH = switch (device) {
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 14.0,
      _ => 14.0,
    };

    final padV = switch (device) {
      DeviceSize.tablet => 11.0,
      DeviceSize.desktop => 12.0,
      _ => 12.0,
    };

    final textSize = switch (device) {
      DeviceSize.tablet => 12.5,
      DeviceSize.desktop => 13.0,
      _ => 13.0,
    };

    return ElevatedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.download_for_offline_outlined, size: 18),
      label: Text(
        'Export',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          fontSize: textSize,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
      ),
    );
  }
}

class _MiniActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MiniActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);

    final padH = switch (device) {
      DeviceSize.mobileSmall => 10.0,
      DeviceSize.mobile => 10.0,
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.0,
    };

    final padV = switch (device) {
      DeviceSize.mobileSmall => 10.0,
      DeviceSize.mobile => 10.0,
      DeviceSize.tablet => 12.0,
      DeviceSize.desktop => 12.0,
    };

    final textSize = switch (device) {
      DeviceSize.mobileSmall => 12.0,
      DeviceSize.mobile => 12.0,
      DeviceSize.tablet => 12.5,
      DeviceSize.desktop => 12.5,
    };

    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          fontSize: textSize,
        ),
      ),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: Colors.grey.shade200),
      ),
    );
  }
}

// ==========================
// Mobile card (PAID)
// ==========================
class _TransactionCard extends StatelessWidget {
  final Transaction transaction;
  final VoidCallback onTap;

  const _TransactionCard({required this.transaction, required this.onTap});

  bool _isPaid(String status) {
    final s = status.toLowerCase().trim();
    return s == 'lunas' ||
        s == 'paid' ||
        s == 'sudah bayar' ||
        s == 'settlement' ||
        s == 'success';
  }

  // ✅ Samakan deteksi Midtrans dengan Desktop:
  // - orderId FN-ORDER-xxxx => Midtrans
  // - id booking-xxx => Midtrans
  // - paymentMethod ada MIDTRANS/SNAP => Midtrans (future-proof)
  // - TETAPI exclude jika paymentMethod adalah cash/TUNAI/DEBIT/KARTU/EDC
  bool _isMidtransTx(Transaction t) {
    final oid = (t.orderId ?? '').toString().trim().toUpperCase();
    final pid = (t.id).toString().trim().toLowerCase();
    final pm = (t.paymentMethod ?? '').toString().trim().toUpperCase();

    // ✅ Flag booking (tapi jangan langsung true dulu)
    final isBookingId =
        oid.startsWith('FN-ORDER-') || pid.startsWith('booking-');
    if (!isBookingId) return false;

    // ✅ EXCLUDE POS/CASH - Ini yang sebelumnya tidak ada di mobile!
    final isCashLike =
        pm == 'TUNAI' ||
        pm == 'CASH' ||
        pm == 'NON-TUNAI' ||
        pm == 'NON TUNAI' ||
        pm == 'DEBIT' ||
        pm == 'KARTU' ||
        pm.contains('EDC');

    if (isCashLike) return false;

    // ✅ MIDTRANS CHANNELS
    final isMidtransChannel =
        pm.contains('QRIS') ||
        pm.contains('GOPAY') ||
        pm.contains('GO-PAY') ||
        pm.contains('CREDIT') ||
        pm.contains('CARD') ||
        pm.contains('VA') ||
        pm.contains('VIRTUAL') ||
        pm.contains('BANK') ||
        pm.contains('TRANSFER') ||
        pm.contains('SHOPEE') ||
        pm.contains('DANA') ||
        pm.contains('OVO') ||
        pm.contains('LINKAJA') ||
        pm.contains('ALFAMART') ||
        pm.contains('INDOMARET') ||
        pm.contains('MIDTRANS') ||
        pm.contains('SNAP');

    return isMidtransChannel;
  }

  String _displayCashier(Transaction t) {
    String normalize(String v) {
      final s = v.trim();
      if (s.isEmpty) return '';
      final lc = s.toLowerCase();
      if (lc == 'null' || lc == '-') return '';
      if (lc == 'system/auto' || lc == 'system' || lc.startsWith('system/')) {
        return 'System';
      }
      final isShiftLabel =
          lc == 'kasir malam' ||
          lc == 'kasir siang' ||
          lc == 'kasir pagi' ||
          lc.startsWith('kasir ');
      if (isShiftLabel) return '';
      return s;
    }

    // ✅ Midtrans apapun channelnya => Biantika
    if (_isMidtransTx(t)) return 'Biantika';

    final cashier = normalize(t.cashierName ?? '');
    if (cashier.isNotEmpty) return cashier;

    final scan = normalize(t.checkinCashierName ?? '');
    if (scan.isNotEmpty) return scan;

    return '-';
  }

  // ========== SAFE HELPERS ==========
  DateTime _safeDate(dynamic dt) {
    if (dt is DateTime) return dt;
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  String _safeStr(dynamic v, {String fallback = '-'}) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? fallback : s;
  }

  int _safeInt(dynamic v, {int fallback = 0}) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    final s = (v ?? '').toString().trim();
    return int.tryParse(s) ?? fallback;
  }

  String _safeStatus(Transaction t) => _safeStr(t.paymentStatus);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;

    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final paid = _isPaid(_safeStatus(transaction));
    final wibDate = toWib(_safeDate(transaction.transactionDate));

    final cardPad = switch (device) {
      DeviceSize.mobileSmall => const EdgeInsets.fromLTRB(12, 10, 10, 10),
      DeviceSize.mobile => const EdgeInsets.fromLTRB(14, 12, 12, 12),
      _ => const EdgeInsets.fromLTRB(14, 12, 12, 12),
    };

    final nameSize = switch (device) {
      DeviceSize.mobileSmall => 13.2,
      DeviceSize.mobile => 14.0,
      _ => 14.5,
    };

    final dateSize = switch (device) {
      DeviceSize.mobileSmall => 11.3,
      DeviceSize.mobile => 12.0,
      _ => 12.2,
    };

    final totalSize = switch (device) {
      DeviceSize.mobileSmall => 13.4,
      DeviceSize.mobile => 14.2,
      _ => 15.0,
    };

    final accentH = switch (device) {
      DeviceSize.mobileSmall => 78.0,
      DeviceSize.mobile => 86.0,
      _ => 92.0,
    };

    Widget header() {
      return LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 300;

          final badge = ConstrainedBox(
            constraints: BoxConstraints(maxWidth: narrow ? 48 : 120),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: _StatusBadge(status: _safeStatus(transaction)),
            ),
          );

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _displayCashier(transaction),
                  style: GoogleFonts.poppins(
                    fontSize: nameSize,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  _safeStr(transaction.paymentMethod, fallback: '-'),
                  style: GoogleFonts.poppins(
                    fontSize: dateSize,
                    color: Colors.grey.shade600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Align(alignment: Alignment.centerRight, child: badge),
              ],
            );
          }

          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 6,
            spacing: 10,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * 0.72),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayCashier(transaction),
                      style: GoogleFonts.poppins(
                        fontSize: nameSize,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _safeStr(transaction.paymentMethod, fallback: '-'),
                      style: GoogleFonts.poppins(
                        fontSize: dateSize,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              badge,
            ],
          );
        },
      );
    }

    Widget totalRow() {
      final totalText = currencyFormatter.format(
        _safeInt(transaction.grandTotal),
      );

      return LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 300;

          final amount = FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              totalText,
              style: GoogleFonts.poppins(
                fontSize: totalSize,
                fontWeight: FontWeight.w800,
                color: Colors.grey.shade900,
                decoration: paid ? null : TextDecoration.lineThrough,
                decorationColor: Colors.red,
                decorationThickness: 2,
              ),
              maxLines: 1,
            ),
          );

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.payments_outlined,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: amount),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Icon(Icons.chevron_right, color: Colors.grey.shade600),
                ),
              ],
            );
          }

          return Row(
            children: [
              Icon(
                Icons.payments_outlined,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(child: amount),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right, color: Colors.grey.shade600),
            ],
          );
        },
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white,
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: accentH,
              decoration: BoxDecoration(
                color: paid ? const Color(0xFF2E7D32) : const Color(0xFFEF6C00),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: cardPad,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    header(),
                    const SizedBox(height: 6),
                    Text(
                      _fmtDateTimeWib.format(wibDate),
                      style: GoogleFonts.poppins(
                        fontSize: dateSize,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: isMobileSmall ? 8 : 10),
                    totalRow(),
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

// ==========================
// Status badge
// ==========================
class _StatusBadge extends StatelessWidget {
  final String? status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);
    final isMobileSmall = device == DeviceSize.mobileSmall;

    final textSize = switch (device) {
      DeviceSize.mobileSmall => 9.0,
      DeviceSize.mobile => 10.5,
      DeviceSize.tablet => 11.0,
      DeviceSize.desktop => 11.0,
    };

    final iconSize = switch (device) {
      DeviceSize.mobileSmall => 14.0,
      DeviceSize.mobile => 13.0,
      DeviceSize.tablet => 14.0,
      DeviceSize.desktop => 14.0,
    };

    Color backgroundColor;
    Color textColor;
    IconData icon;
    String displayText;

    final raw = (status ?? '').trim();
    switch (raw.toLowerCase()) {
      case 'lunas':
      case 'paid':
      case 'sudah bayar':
      case 'settlement':
      case 'success':
        backgroundColor = const Color(0xFFE8F5E8);
        textColor = const Color(0xFF2E7D32);
        icon = Icons.check_circle;
        displayText = 'Lunas';
        break;
      case 'pending':
      case 'menunggu':
      case 'belum bayar':
        backgroundColor = const Color(0xFFFFF3E0);
        textColor = const Color(0xFFEF6C00);
        icon = Icons.schedule;
        displayText = 'Menunggu';
        break;
      case 'batal':
      case 'cancelled':
      case 'dibatalkan':
        backgroundColor = const Color(0xFFFFEBEE);
        textColor = const Color(0xFFC62828);
        icon = Icons.cancel;
        displayText = 'Batal';
        break;
      case 'processing':
      case 'diproses':
        backgroundColor = const Color(0xFFE3F2FD);
        textColor = const Color(0xFF1565C0);
        icon = Icons.hourglass_empty;
        displayText = 'Diproses';
        break;
      case 'failed':
      case 'gagal':
        backgroundColor = const Color(0xFFFCE4EC);
        textColor = const Color(0xFFAD1457);
        icon = Icons.error;
        displayText = 'Gagal';
        break;
      default:
        backgroundColor = const Color(0xFFF5F5F5);
        textColor = const Color(0xFF616161);
        icon = Icons.help_outline;
        displayText = raw.isEmpty ? '-' : raw;
    }

    return Container(
      padding: isMobileSmall
          ? const EdgeInsets.all(6)
          : const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: textColor.withOpacity(0.18), width: 1),
      ),
      child: isMobileSmall
          ? Icon(icon, size: iconSize, color: textColor)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: iconSize, color: textColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    displayText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: textSize,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
