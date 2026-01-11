// lib/screens/content/transaksi/riwayat_penjualan_content.dart
// ignore_for_file: file_names

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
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

/// ===============================================================
/// ✅ TIMEZONE FIX (Asia/Jakarta / WIB)
/// ===============================================================
/// Catatan penting:
/// - Tanpa package timezone, kita tidak bisa “convert timezone” secara robust
///   untuk semua kasus (DST, dll). Tapi Indonesia (Asia/Jakarta) offsetnya stabil
///   WIB = UTC+7, jadi aman pakai offset +7.
/// - Banyak backend kirim waktu UTC (Z) atau epoch UTC.
/// - Kalau DateTime yang kamu dapat sudah local, kita biarkan.
/// - Kalau DateTime UTC, kita ubah jadi WIB.
/// ===============================================================
DateTime toWib(DateTime dt) {
  if (dt.isUtc) {
    return dt.toLocal().add(const Duration(hours: 0)).toWibAssumeLocal();
  }
  // bila dt dianggap local, kita asumsikan itu local device (bisa bukan WIB).
  // Untuk memaksa WIB, kita geser ke WIB secara fixed:
  return dt.toWibAssumeLocal();
}

/// Mengubah DateTime "local device" -> WIB (fixed UTC+7) tanpa plugin timezone.
/// Jika device timezone bukan WIB, hasil jamnya akan mengikuti konversi fixed UTC+7
/// berdasarkan UTC moment.
extension _WibExt on DateTime {
  DateTime toWibAssumeLocal() {
    // Konversi moment ke UTC, lalu tambah 7 jam => WIB
    final utc = isUtc ? this : toUtc();
    return utc.add(const Duration(hours: 7));
  }
}

/// Format helper (WIB)
final DateFormat _fmtDateTimeWib = DateFormat('d MMM yyyy, HH:mm', 'id_ID');
final DateFormat _fmtDateOnlyWib = DateFormat('dd MMM yyyy', 'id_ID');
final DateFormat _fmtExportNowWib = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');
final DateFormat _fmtExportFileNameWib = DateFormat('yyyyMMdd_HHmm', 'id_ID');
final DateFormat _fmtDateTimeShortWib = DateFormat('dd/MM/yyyy HH:mm', 'id_ID');

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final Function(String) onSearchChanged;
  final bool isLoading;

  const _SearchField({
    required this.controller,
    required this.onSearchChanged,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;

        return TextField(
          controller: controller,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Cari kasir, telepon, atau event...',
            hintStyle: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade500,
            ),
            prefixIcon: Icon(Icons.search, color: Colors.grey.shade600),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: theme.colorScheme.primary.withOpacity(0.35),
                width: 1.5,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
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
          style: GoogleFonts.poppins(fontSize: 14),
        );
      },
    );
  }
}

class RiwayatPenjualanContent extends StatefulWidget {
  const RiwayatPenjualanContent({super.key});

  @override
  State<RiwayatPenjualanContent> createState() =>
      _RiwayatPenjualanContentState();
}

class _RiwayatPenjualanContentState extends State<RiwayatPenjualanContent> {
  late List<Transaction> transactions;
  late List<Transaction> filteredTransactions;

  int? sortColumnIndex;
  bool isAscending = true;

  DateTimeRange? selectedDateRange;
  String searchQuery = '';

  Timer? _searchDebounceTimer;
  bool _isSearchLoading = false;

  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    transactions = [];
    filteredTransactions = [];
    _searchController = TextEditingController();
    _loadTransactionsWithFilters();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  bool _isPaid(String status) {
    final s = status.toLowerCase();
    return s == 'lunas' || s == 'paid' || s == 'sudah bayar';
  }

  void _applyFilters() {
    final query = searchQuery.trim();
    if (query.isEmpty || query.length >= 2) {
      _loadTransactionsWithFilters(
        searchQuery: query.isEmpty ? null : query,
        dateRange: selectedDateRange,
      );
    } else {
      if (mounted) setState(() => _isSearchLoading = false);
    }
  }

  void _searchTransactions(String query) {
    searchQuery = query;
    _searchDebounceTimer?.cancel();

    setState(() => _isSearchLoading = true);

    _searchDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _applyFilters();
    });
  }

  void _loadTransactionsWithFilters({
    String? searchQuery,
    DateTimeRange? dateRange,
  }) {
    final authState = context.read<AuthBloc>().state;

    String? currentUserName;
    String? currentUserPhone;

    if (authState is AuthAuthenticated) {
      currentUserName = authState.user.name;
      currentUserPhone = authState.user.phone;

      if (authState.user.role.name.toLowerCase() == 'kasir') {
        context.read<SalesHistoryBloc>().add(
          LoadSalesHistory(
            currentUserName: currentUserName,
            currentUserPhone: currentUserPhone,
            searchQuery: searchQuery,
            startDate: dateRange?.start,
            endDate: dateRange?.end,
          ),
        );
        return;
      }
    }

    context.read<SalesHistoryBloc>().add(
      LoadSalesHistory(
        currentUserName: null,
        currentUserPhone: null,
        searchQuery: searchQuery,
        startDate: dateRange?.start,
        endDate: dateRange?.end,
      ),
    );
  }

  /// ✅ Anti-crash sort: tidak pernah compare nilai null
  void onSort(int columnIndex, bool ascending) {
    setState(() {
      sortColumnIndex = columnIndex;
      isAscending = ascending;

      filteredTransactions.sort((a, b) {
        int cmp;
        switch (columnIndex) {
          case 0:
            // ✅ sort pakai WIB
            cmp = toWib(a.transactionDate).compareTo(toWib(b.transactionDate));
            break;
          case 1:
            cmp = (a.cashierName ?? '').toLowerCase().compareTo(
              (b.cashierName ?? '').toLowerCase(),
            );
            break;
          case 2:
            cmp = (a.grandTotal ?? 0).compareTo(b.grandTotal ?? 0);
            break;
          case 3:
            cmp = a.paymentStatus.toLowerCase().compareTo(
              b.paymentStatus.toLowerCase(),
            );
            break;
          default:
            cmp = toWib(a.transactionDate).compareTo(toWib(b.transactionDate));
        }
        return ascending ? cmp : -cmp;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (state is SalesHistoryError) {
          if (mounted) setState(() => _isSearchLoading = false);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        } else if (state is SalesHistoryLoaded) {
          if (mounted) setState(() => _isSearchLoading = false);
        }
      },
      child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
        builder: (context, state) {
          if (state is SalesHistoryLoading) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final bool isDesktop = constraints.maxWidth > 900;
                return isDesktop
                    ? _buildDesktopLoadingState()
                    : _buildMobileLoadingState();
              },
            );
          }

          if (state is SalesHistoryLoaded) {
            transactions = List.of(state.transactions);

            // ✅ sort default: terbaru dulu pakai WIB
            transactions.sort(
              (a, b) =>
                  toWib(b.transactionDate).compareTo(toWib(a.transactionDate)),
            );
            filteredTransactions = List.from(transactions);
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth > 900;

              final padding = EdgeInsets.symmetric(
                vertical: isDesktop ? 14 : 18,
                horizontal: isDesktop ? 36 : 18,
              );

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
                            searchQuery: searchQuery.isEmpty
                                ? null
                                : searchQuery,
                            dateRange: selectedDateRange,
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

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Histori Penjualan',
                style: GoogleFonts.poppins(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Pantau transaksi, filter periode, cari data, dan export laporan.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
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
                '${filteredTransactions.length} transaksi',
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

    return Row(
      children: [
        Expanded(
          child: Text(
            'Histori Penjualan',
            style: GoogleFonts.poppins(
              fontSize: 24,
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
  // TOOLBAR (range + search + reset)
  // ==========================

  Widget _buildToolbarCard({required bool isDesktop}) {
    final theme = Theme.of(context);

    final rangeText = selectedDateRange == null
        ? 'Semua periode'
        : '${_fmtDateOnlyWib.format(toWib(selectedDateRange!.start))}  —  ${_fmtDateOnlyWib.format(toWib(selectedDateRange!.end))}';

    return Container(
      padding: const EdgeInsets.all(14),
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
          ? Row(
              children: [
                Expanded(child: _buildRangePickerTile(rangeText)),
                const SizedBox(width: 12),
                SizedBox(
                  width: 380,
                  child: _SearchField(
                    controller: _searchController,
                    onSearchChanged: _searchTransactions,
                    isLoading: _isSearchLoading,
                  ),
                ),
                const SizedBox(width: 12),
                _MiniActionButton(
                  icon: Icons.refresh,
                  label: 'Reset',
                  onTap: () {
                    setState(() {
                      selectedDateRange = null;
                      searchQuery = '';
                      _searchController.clear();
                    });
                    _loadTransactionsWithFilters();
                  },
                ),
              ],
            )
          : Column(
              children: [
                _buildRangePickerTile(rangeText),
                const SizedBox(height: 12),
                _SearchField(
                  controller: _searchController,
                  onSearchChanged: _searchTransactions,
                  isLoading: _isSearchLoading,
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: _MiniActionButton(
                    icon: Icons.refresh,
                    label: 'Reset',
                    onTap: () {
                      setState(() {
                        selectedDateRange = null;
                        searchQuery = '';
                        _searchController.clear();
                      });
                      _loadTransactionsWithFilters();
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildRangePickerTile(String rangeText) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 30)),
          initialDateRange:
              selectedDateRange ??
              DateTimeRange(
                start: DateTime.now().subtract(const Duration(days: 30)),
                end: DateTime.now(),
              ),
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
          // ✅ simpan range apa adanya, tapi tampilan kita format WIB
          setState(() => selectedDateRange = picked);
          _loadTransactionsWithFilters(
            searchQuery: searchQuery.isEmpty ? null : searchQuery,
            dateRange: picked,
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                      fontSize: 12,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rangeText,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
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
  // MAIN CARD (Daftar Transaksi)
  // ==========================

  Widget _buildMainCard({required bool isDesktop}) {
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
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Daftar Transaksi',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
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
                    '${filteredTransactions.length} data',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (filteredTransactions.isEmpty)
            _buildEmptyElegant()
          else
            isDesktop
                ? _buildDesktopTableLikeScreenshot(filteredTransactions)
                : _buildMobileList(filteredTransactions),
        ],
      ),
    );
  }

  Widget _buildMobileList(List<Transaction> txs) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: txs
            .map(
              (t) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TransactionCard(transaction: t),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildEmptyElegant() {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 18),
      child: Column(
        children: [
          Container(
            width: 86,
            height: 86,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.07),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: theme.colorScheme.primary.withOpacity(0.12),
              ),
            ),
            child: Icon(
              Icons.inbox_outlined,
              size: 38,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Belum ada transaksi',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Coba ubah periode atau kata kunci pencarian.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ==========================
  // ✅ DESKTOP TABLE (CUSTOM mirip screenshot) + WIB time
  // ==========================

  Widget _buildDesktopTableLikeScreenshot(List<Transaction> txs) {
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    // ratio kolom mirip screenshot
    const wDate = 2.2;
    const wCashier = 1.4;
    const wTotal = 1.2;
    const wStatus = 1.8;
    const wAction = 0.6;

    Widget headerCell(
      String text, {
      required int flex,
      Alignment align = Alignment.centerLeft,
      bool highlight = false,
    }) {
      return Expanded(
        flex: flex,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          alignment: align,
          decoration: BoxDecoration(
            color: highlight ? Colors.grey.shade50 : Colors.transparent,
          ),
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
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
          // header row
          Container(
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  children: [
                    headerCell('Tanggal Transaksi', flex: (wDate * 10).toInt()),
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

          // rows
          ...txs.asMap().entries.map((entry) {
            final i = entry.key;
            final t = entry.value;
            final paid = _isPaid(t.paymentStatus);
            final total = t.grandTotal ?? 0;

            final wibDate = toWib(t.transactionDate);

            return _HoverRow(
              index: i,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BlocProvider.value(
                      value: context.read<SalesHistoryBloc>(),
                      child: SalesDetailScreen(salesId: t.id),
                    ),
                  ),
                );
              },
              child: Container(
                color: Colors.white,
                child: Column(
                  children: [
                    Row(
                      children: [
                        _cell(
                          _fmtDateTimeWib.format(wibDate),
                          flex: (wDate * 10).toInt(),
                        ),
                        _cell(
                          t.cashierName ?? '-',
                          flex: (wCashier * 10).toInt(),
                          highlight: true,
                        ),
                        _cell(
                          currency.format(total),
                          flex: (wTotal * 10).toInt(),
                          align: Alignment.centerRight,
                          bold: true,
                          strike: !paid,
                        ),
                        Expanded(
                          flex: (wStatus * 10).toInt(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            alignment: Alignment.centerLeft,
                            child: _StatusBadge(status: t.paymentStatus),
                          ),
                        ),
                        Expanded(
                          flex: (wAction * 10).toInt(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.remove_red_eye_outlined,
                              size: 18,
                              color: Colors.grey.shade300,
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
  }) {
    return Expanded(
      flex: flex,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        alignment: align,
        decoration: BoxDecoration(
          color: highlight ? Colors.grey.shade50 : Colors.transparent,
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: 12.5,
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
                  'Total Transaksi: ${filteredTransactions.length}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                if (selectedDateRange != null) ...[
                  pw.Text(
                    'Periode: ${DateFormat('dd/MM/yyyy').format(toWib(selectedDateRange!.start))} - ${DateFormat('dd/MM/yyyy').format(toWib(selectedDateRange!.end))}',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                ],
                pw.SizedBox(height: 18),
              ],
            );
          },
        ),
      );

      final headers = ['No', 'Tanggal (WIB)', 'Kasir', 'Total', 'Status'];
      final data = filteredTransactions.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final t = entry.value;
        final wibDate = toWib(t.transactionDate);
        return [
          index.toString(),
          _fmtDateTimeShortWib.format(wibDate),
          t.cashierName ?? '',
          currency.format(t.grandTotal ?? 0),
          (t.paymentStatus.isNotEmpty) ? t.paymentStatus : '-',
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
              },
            );
          },
        ),
      );

      final output = await getTemporaryDirectory();
      final file = File(
        '${output.path}/laporan_penjualan_${_fmtExportFileNameWib.format(nowWib)}.pdf',
      );
      await file.writeAsBytes(await pdf.save());

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Tiket (WIB)');

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('✅ PDF berhasil di-export')));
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
        'No,Tanggal Transaksi (WIB),Kasir,Total Pembayaran,Status Pembayaran',
      );

      for (var i = 0; i < filteredTransactions.length; i++) {
        final t = filteredTransactions[i];
        final total = (t.grandTotal ?? 0);
        final wibDate = toWib(t.transactionDate);

        final row = [
          (i + 1).toString(),
          _fmtDateTimeShortWib.format(wibDate),
          t.cashierName ?? '',
          total.toString(),
          t.paymentStatus,
        ];
        csvData.writeln(
          row.map((cell) => '"${cell.replaceAll('"', '""')}"').join(','),
        );
      }

      final output = await getTemporaryDirectory();
      final nowWib = toWib(DateTime.now());
      final file = File(
        '${output.path}/laporan_penjualan_${_fmtExportFileNameWib.format(nowWib)}.csv',
      );
      await file.writeAsString(csvData.toString());

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Tiket (WIB)');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Excel (CSV) berhasil di-export')),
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

  Widget _buildDesktopLoadingState() {
    return Shimmer.fromColors(
      baseColor: ShimmerWidgets.baseColor,
      highlightColor: ShimmerWidgets.highlightColor,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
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
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Container(
                        height: 14,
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
                        height: 14,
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
                        height: 14,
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
                        height: 14,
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

  Widget _buildMobileLoadingState() {
    return Padding(
      padding: const EdgeInsets.all(18.0),
      child: Column(
        children: List.generate(
          6,
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Shimmer.fromColors(
              baseColor: ShimmerWidgets.baseColor,
              highlightColor: ShimmerWidgets.highlightColor,
              child: Container(
                height: 88,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
              ),
            ),
          ),
        ),
      ),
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

    return ElevatedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.download_for_offline_outlined, size: 18),
      label: Text(
        'Export',
        style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: Colors.grey.shade200),
      ),
    );
  }
}

// ==========================
// Mobile card
// ==========================
class _TransactionCard extends StatelessWidget {
  final Transaction transaction;
  const _TransactionCard({required this.transaction});

  bool _isPaid(String status) {
    final s = status.toLowerCase();
    return s == 'lunas' || s == 'paid' || s == 'sudah bayar';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final paid = _isPaid(transaction.paymentStatus);
    final wibDate = toWib(transaction.transactionDate);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => BlocProvider.value(
              value: context.read<SalesHistoryBloc>(),
              child: SalesDetailScreen(salesId: transaction.id),
            ),
          ),
        );
      },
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
            // accent bar
            Container(
              width: 6,
              height: 92,
              decoration: BoxDecoration(
                color: paid ? const Color(0xFF2E7D32) : const Color(0xFFEF6C00),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            transaction.cashierName ?? '-',
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _StatusBadge(status: transaction.paymentStatus),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _fmtDateTimeWib.format(wibDate),
                      style: GoogleFonts.poppins(
                        fontSize: 12.2,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.payments_outlined,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            currencyFormatter.format(
                              transaction.grandTotal ?? 0,
                            ),
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.grey.shade900,
                              decoration: paid
                                  ? null
                                  : TextDecoration.lineThrough,
                              decorationColor: Colors.red,
                              decorationThickness: 2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.chevron_right, color: Colors.grey.shade600),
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

// ==========================
// Status badge
// ==========================
class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color backgroundColor;
    Color textColor;
    IconData icon;
    String displayText;

    switch (status.toLowerCase()) {
      case 'lunas':
      case 'paid':
      case 'sudah bayar':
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
        displayText = 'Menunggu Pembayaran';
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
        displayText = status.isEmpty ? '-' : status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: textColor.withOpacity(0.18), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 6),
          Text(
            displayText,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
