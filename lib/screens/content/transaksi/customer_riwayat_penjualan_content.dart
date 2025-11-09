import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';
import 'package:funderland_indonesia/screens/content/transaksi/customer_sales_detail_screen.dart';

class CustomerRiwayatPenjualanContent extends StatefulWidget {
  const CustomerRiwayatPenjualanContent({super.key});

  @override
  State<CustomerRiwayatPenjualanContent> createState() =>
      _CustomerRiwayatPenjualanContentState();
}

class _CustomerRiwayatPenjualanContentState
    extends State<CustomerRiwayatPenjualanContent>
    with TickerProviderStateMixin {
  late List<CustomerTransaction> transactions;
  late List<CustomerTransaction> filteredTransactions;
  int? sortColumnIndex;
  bool isAscending = true;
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

    transactions = [];
    filteredTransactions = [];

    // Get logged-in customer information
    final customerAuthState = context.read<CustomerAuthBloc>().state;

    if (customerAuthState is CustomerAuthAuthenticated) {}

    // Initial load without filters
    _loadTransactions();

    // Add a small delay to ensure bloc is ready, then load again if needed
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted && transactions.isEmpty) {
        _loadTransactions();
      }
    });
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

  List<CustomerTransaction> get _filteredTransactions {
    if (_searchQuery.isEmpty) return transactions;
    return transactions.where((transaction) {
      return transaction.eventName.toLowerCase().contains(_searchQuery) ||
          (transaction.orderId?.toLowerCase().contains(_searchQuery) ??
              false) ||
          (transaction.displayCustomerName.toLowerCase().contains(
            _searchQuery,
          ));
    }).toList();
  }

  void _loadTransactions() {
    // Get logged-in customer information
    final customerAuthState = context.read<CustomerAuthBloc>().state;

    if (customerAuthState is CustomerAuthAuthenticated) {
    } else {}
    context.read<CustomerSalesHistoryBloc>().add(
      LoadCustomerSalesHistory(
        searchQuery: null, // No search
        startDate: null, // No date filter
        endDate: null,
      ),
    );
    _fadeController.forward();
  }

  void onSort(int columnIndex, bool ascending) {
    setState(() {
      sortColumnIndex = columnIndex;
      isAscending = ascending;
      transactions.sort((a, b) {
        dynamic valueA, valueB;
        switch (columnIndex) {
          case 0: // Date
            valueA = a.bookingDate;
            valueB = b.bookingDate;
            break;
          case 1: // Event
            valueA = a.eventName;
            valueB = b.eventName;
            break;
          case 2: // Amount
            valueA = a.totalAmount;
            valueB = b.totalAmount;
            break;
          case 3: // Status
            valueA = a.paymentStatus;
            valueB = b.paymentStatus;
            break;
          default:
            valueA = a.bookingDate;
            valueB = b.bookingDate;
        }
        return ascending
            ? Comparable.compare(valueA, valueB)
            : Comparable.compare(valueB, valueA);
      });
      // No need to re-filter since we're using backend filtering now
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
      listener: (context, state) {
        if (state is CustomerSalesHistoryError) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        }
      },
      child: BlocBuilder<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
        builder: (context, state) {
          if (state is CustomerSalesHistoryLoading) {
            return _buildElegantLoadingState();
          }

          if (state is CustomerSalesHistoryLoaded) {
            transactions = state.transactions;
          } else if (state is CustomerSalesHistoryError) {
            return _buildErrorState(state.message);
          }

          return FadeTransition(
            opacity: _fadeAnimation,
            child: _buildMainContent(),
          );
        },
      ),
    );
  }

  Widget _buildElegantLoadingState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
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
              color: Colors.blue.withOpacity(0.1),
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
                  colors: [Colors.blue, Colors.blueAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(40),
              ),
              child: Shimmer.fromColors(
                baseColor: Colors.grey[300]!,
                highlightColor: Colors.grey[100]!,
                child: const Icon(
                  Icons.receipt_long,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Memuat Riwayat Transaksi...',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 16),
            const SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                strokeWidth: 3,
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
                gradient: const LinearGradient(
                  colors: [Colors.red, Colors.redAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(40),
              ),
              child: Shimmer.fromColors(
                baseColor: Colors.grey[300]!,
                highlightColor: Colors.grey[100]!,
                child: const Icon(
                  Icons.error_outline,
                  color: Colors.white,
                  size: 40,
                ),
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
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadTransactions,
              icon: Shimmer.fromColors(
                baseColor: Colors.grey[300]!,
                highlightColor: Colors.grey[100]!,
                child: const Icon(Icons.refresh),
              ),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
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

  Widget _buildMainContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 900;

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.grey.shade50, Colors.white, Colors.grey.shade50],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Column(
            children: [
              if (!isDesktop) _buildSearchBar(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    _loadTransactions();
                  },
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      vertical: isDesktop ? 8 : 24,
                      horizontal: isDesktop ? 40 : 24,
                    ),
                    child: isDesktop
                        ? _buildDesktopCardWithoutFilters()
                        : _buildMobileView(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
            // ignore: deprecated_member_use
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
          hintText: 'Cari transaksi...',
          hintStyle: GoogleFonts.poppins(
            color: Colors.grey.shade500,
            fontSize: 16,
          ),
          prefixIcon: Container(
            margin: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Colors.blue, Colors.blueAccent],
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

  Widget _buildDesktopCardWithoutFilters() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header dengan gradient berbeda dari admin
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade500, Colors.blue.shade700],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Riwayat Pembelian Tiket',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pantau semua transaksi pembelian tiket Anda',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    // ignore: deprecated_member_use
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          _buildDesktopTable(_filteredTransactions),
        ],
      ),
    );
  }

  // --- PERBAIKAN DI SINI ---
  Widget _buildMobileView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header dengan background berbeda dari admin
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.blue.shade400, Colors.blue.shade600],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                // ignore: deprecated_member_use
                color: Colors.blue.shade200.withOpacity(0.5),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Riwayat Pembelian',
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Pantau semua pembelian tiket Anda',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  // ignore: deprecated_member_use
                  color: Colors.white.withOpacity(0.9),
                ),
              ),
            ],
          ),
        ),
        _filteredTransactions.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    children: [
                      Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        child: Icon(
                          Icons.receipt_long_outlined,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Belum ada pembelian tiket',
                        style: GoogleFonts.poppins(
                          color: Colors.grey.shade600,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                children: _filteredTransactions.map((transaction) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: _TransactionCard(transaction: transaction),
                  );
                }).toList(),
              ),
      ],
    );
  }

  Widget _buildDesktopTable(List<CustomerTransaction> transactions) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMM yyyy, HH:mm', 'id_ID');

    // Helper function to convert UTC to Jakarta time
    DateTime toJakartaTime(DateTime utcDate) {
      final jakarta = tz.getLocation('Asia/Jakarta');
      return tz.TZDateTime.from(utcDate, jakarta);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Make table responsive based on available width
        final availableWidth = constraints.maxWidth;
        final isVeryWide = availableWidth > 1400;
        final isWide = availableWidth > 1200;

        // Adjust column spacing and font sizes based on width
        final columnSpacing = isVeryWide
            ? 32.0
            : isWide
            ? 24.0
            : 16.0;
        final fontSize = isVeryWide ? 16.0 : 14.0;
        final headerFontSize = isVeryWide ? 16.0 : 14.0;

        return Container(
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
                color: Colors.grey.withOpacity(0.2),
                spreadRadius: 2,
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: availableWidth),
                child: DataTable(
                  sortColumnIndex: sortColumnIndex,
                  sortAscending: isAscending,
                  headingRowColor: WidgetStatePropertyAll(Colors.blue.shade100),
                  headingTextStyle: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                    fontSize: headerFontSize,
                  ),
                  dataTextStyle: GoogleFonts.poppins(fontSize: fontSize),
                  columnSpacing: columnSpacing,
                  horizontalMargin: isVeryWide ? 32 : 24,
                  columns: [
                    DataColumn(
                      label: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isVeryWide
                              ? 200
                              : isWide
                              ? 180
                              : 150,
                        ),
                        child: Text(
                          'Tanggal Pembelian',
                          style: GoogleFonts.poppins(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      onSort: onSort,
                    ),
                    DataColumn(
                      label: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isVeryWide
                              ? 300
                              : isWide
                              ? 250
                              : 200,
                        ),
                        child: Text(
                          'Event',
                          style: GoogleFonts.poppins(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      onSort: onSort,
                    ),
                    DataColumn(
                      label: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isVeryWide
                              ? 180
                              : isWide
                              ? 160
                              : 140,
                        ),
                        child: Text(
                          'Total Pembayaran',
                          style: GoogleFonts.poppins(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      onSort: onSort,
                      numeric: true,
                    ),
                    DataColumn(
                      label: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isVeryWide
                              ? 120
                              : isWide
                              ? 100
                              : 80,
                        ),
                        child: Text(
                          'Status',
                          style: GoogleFonts.poppins(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      onSort: onSort,
                    ),
                    DataColumn(
                      label: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isVeryWide
                              ? 100
                              : isWide
                              ? 80
                              : 70,
                        ),
                        child: Text(
                          'Actions',
                          style: GoogleFonts.poppins(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  rows: transactions
                      .map(
                        (transaction) => DataRow(
                          color: WidgetStateProperty.resolveWith<Color?>((
                            states,
                          ) {
                            if (states.contains(WidgetState.hovered)) {
                              // ignore: deprecated_member_use
                              return Colors.blue.withOpacity(0.1);
                            }
                            return transactions.indexOf(transaction).isEven
                                ? Colors.grey.shade50
                                : Colors.white;
                          }),
                          cells: [
                            DataCell(
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isVeryWide
                                      ? 200
                                      : isWide
                                      ? 180
                                      : 150,
                                ),
                                child: Text(
                                  dateFormatter.format(
                                    toJakartaTime(transaction.bookingDate),
                                  ),
                                  style: GoogleFonts.poppins(
                                    color: Colors.grey.shade700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            DataCell(
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isVeryWide
                                      ? 300
                                      : isWide
                                      ? 250
                                      : 200,
                                ),
                                child: Text(
                                  transaction.eventName,
                                  style: GoogleFonts.poppins(
                                    color: Colors.grey.shade800,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            DataCell(
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isVeryWide
                                      ? 180
                                      : isWide
                                      ? 160
                                      : 140,
                                ),
                                child: Text(
                                  currencyFormatter.format(
                                    transaction.totalAmount,
                                  ),
                                  style: GoogleFonts.poppins(
                                    color: Colors.blue.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            DataCell(
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isVeryWide
                                      ? 120
                                      : isWide
                                      ? 100
                                      : 80,
                                ),
                                child: _StatusBadge(
                                  status: transaction.paymentStatus,
                                ),
                              ),
                            ),
                            DataCell(
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: IconButton(
                                  icon: Shimmer.fromColors(
                                    baseColor: Colors.grey[300]!,
                                    highlightColor: Colors.grey[100]!,
                                    child: const Icon(
                                      Icons.visibility_outlined,
                                      color: Colors.blue,
                                      size: 20,
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            BlocProvider.value(
                                              value: context
                                                  .read<
                                                    CustomerSalesHistoryBloc
                                                  >(),
                                              child: CustomerSalesDetailScreen(
                                                Transaction: transaction,
                                              ),
                                            ),
                                      ),
                                    );
                                  },
                                  tooltip: 'Lihat Detail',
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TransactionCard extends StatelessWidget {
  final CustomerTransaction transaction;
  const _TransactionCard({required this.transaction});

  // Helper function to convert UTC to Jakarta time
  DateTime toJakartaTime(DateTime utcDate) {
    final jakarta = tz.getLocation('Asia/Jakarta');
    return tz.TZDateTime.from(utcDate, jakarta);
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');

    return Container(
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
            color: Colors.grey.withOpacity(0.2),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => BlocProvider.value(
                  value: context.read<CustomerSalesHistoryBloc>(),
                  child: CustomerSalesDetailScreen(Transaction: transaction),
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          // ignore: deprecated_member_use
          splashColor: Colors.blue.withOpacity(0.1),
          // ignore: deprecated_member_use
          highlightColor: Colors.blue.withOpacity(0.05),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Event Icon
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.blue.shade400, Colors.blue.shade600],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: const Icon(
                      Icons.event,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // Event Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.eventName,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade800,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: Icon(
                              Icons.calendar_today,
                              size: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              dateFormatter.format(
                                toJakartaTime(transaction.bookingDate),
                              ),
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: Icon(
                              Icons.confirmation_number,
                              size: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Order ID: ${transaction.orderId}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 16),

                // Price and Status
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      currencyFormatter.format(transaction.totalAmount),
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _StatusBadge(status: transaction.paymentStatus),
                  ],
                ),

                const SizedBox(width: 12),

                // Action Button
                Container(
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: IconButton(
                    icon: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Icon(
                        Icons.arrow_forward_ios,
                        color: Colors.blue.shade600,
                        size: 20,
                      ),
                    ),
                    onPressed: () {
                      // Customer can always access their own sales details
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => BlocProvider.value(
                            value: context.read<CustomerSalesHistoryBloc>(),
                            child: CustomerSalesDetailScreen(
                              Transaction: transaction,
                            ),
                          ),
                        ),
                      );
                    },
                    tooltip: 'Lihat Detail',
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

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color backgroundColor;
    Color textColor;
    switch (status.toLowerCase()) {
      case 'lunas':
      case 'paid':
      case 'sudah bayar':
      case 'berhasil':
      case 'success':
        backgroundColor = Colors.green.shade100;
        textColor = Colors.green.shade800;
        break;
      case 'pending':
      case 'diproses':
      case 'processing':
      case 'menunggu':
        backgroundColor = Colors.orange.shade100;
        textColor = Colors.orange.shade800;
        break;
      case 'batal':
      case 'cancelled':
      case 'gagal':
      case 'failed':
      case 'ditolak':
        backgroundColor = Colors.red.shade100;
        textColor = Colors.red.shade800;
        break;
      case 'expired':
      case 'kadaluarsa':
        backgroundColor = Colors.purple.shade100;
        textColor = Colors.purple.shade800;
        break;
      default:
        backgroundColor = Colors.grey.shade200;
        textColor = Colors.grey.shade800;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }
}
