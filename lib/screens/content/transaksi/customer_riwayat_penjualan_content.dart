import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:shimmer/shimmer.dart';

import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_event.dart';
import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_state.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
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
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  List<CustomerTransaction> _transactions = [];

  int? _sortColumnIndex;
  bool _sortAscending = true;

  // ================= INIT =================
  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

    _loadTransactions();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildPaginationBar({required bool isMobile}) {
    if (_totalItems == 0) return const SizedBox.shrink();

    final page = _page.clamp(1, _totalPages);

    return Container(
      padding: EdgeInsets.fromLTRB(16, isMobile ? 10 : 12, 16, 12),
      child: Row(
        children: [
          Text(
            'Total: $_totalItems',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),

          DropdownButton<int>(
            value: _perPage,
            items: const [10, 20, 50]
                .map(
                  (v) =>
                      DropdownMenuItem(value: v, child: Text('$v / halaman')),
                )
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _perPage = v;
                _page = 1;
              });
            },
          ),
          const SizedBox(width: 8),

          IconButton(
            tooltip: 'Sebelumnya',
            onPressed: page <= 1
                ? null
                : () => setState(() => _page = page - 1),
            icon: const Icon(Icons.chevron_left),
          ),
          Text(
            'Hal $page / $_totalPages',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade800,
            ),
          ),
          IconButton(
            tooltip: 'Berikutnya',
            onPressed: page >= _totalPages
                ? null
                : () => setState(() => _page = page + 1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  // ===== Pagination (client-side) =====
  int _page = 1;
  int _perPage = 10;

  int get _totalItems => _filteredTransactions.length;

  int get _totalPages {
    final t = _totalItems;
    if (t == 0) return 1;
    return (t / _perPage).ceil();
  }

  List<CustomerTransaction> get _paginatedItems {
    final items = _filteredTransactions;
    if (items.isEmpty) return [];

    // jaga-jaga kalau page melebihi total page
    final safePage = _page.clamp(1, _totalPages);
    final start = (safePage - 1) * _perPage;
    if (start >= items.length) return [];

    final end = (start + _perPage).clamp(0, items.length);
    return items.sublist(start, end);
  }

  void _resetPage() {
    if (_page != 1) setState(() => _page = 1);
  }

  // ================= HELPERS =================
  static DateTime _toJakartaTime(DateTime utc) {
    final jakarta = tz.getLocation('Asia/Jakarta');
    return tz.TZDateTime.from(utc, jakarta);
  }

  String normalizeStatus(String s) {
    final v = s.toLowerCase().trim();
    if (['paid', 'lunas', 'sudah bayar', 'success', 'berhasil'].contains(v)) {
      return 'Sudah Bayar';
    }
    if (['pending', 'diproses', 'processing', 'menunggu'].contains(v)) {
      return 'Pending';
    }
    if (['failed', 'gagal', 'batal', 'cancelled', 'ditolak'].contains(v)) {
      return 'Gagal';
    }
    if (['expired', 'kadaluarsa'].contains(v)) {
      return 'Kadaluarsa';
    }
    return 'Tidak Diketahui';
  }

  // ================= DATA =================
  List<CustomerTransaction> get _filteredTransactions {
    final paidOnly = _transactions.where((t) {
      return normalizeStatus(t.paymentStatus) == 'Sudah Bayar';
    });

    if (_searchQuery.isEmpty) return paidOnly.toList();

    return paidOnly.where((t) {
      final event = t.eventName.toLowerCase();
      final order = (t.orderId ?? '').toLowerCase();
      final customer = t.displayCustomerName.toLowerCase();
      return event.contains(_searchQuery) ||
          order.contains(_searchQuery) ||
          customer.contains(_searchQuery);
    }).toList();
  }

  void _loadTransactions() {
    context.read<CustomerSalesHistoryBloc>().add(
      LoadCustomerSalesHistory(
        searchQuery: null,
        startDate: null,
        endDate: null,
      ),
    );
    _fadeController.forward(from: 0);
  }

  void _openDetail(CustomerTransaction t) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<CustomerSalesHistoryBloc>(),
          child: CustomerSalesDetailScreen(transaction: t),
        ),
      ),
    );
  }

  void _onSort(int columnIndex, bool ascending) {
    setState(() {
      _sortColumnIndex = columnIndex;
      _sortAscending = ascending;

      _transactions.sort((a, b) {
        dynamic va;
        dynamic vb;

        switch (columnIndex) {
          case 0: // tanggal
            va = a.bookingDate;
            vb = b.bookingDate;
            break;
          case 1: // event
            va = a.eventName.toLowerCase();
            vb = b.eventName.toLowerCase();
            break;
          case 2: // total
            va = a.totalAmount;
            vb = b.totalAmount;
            break;
          case 3: // status
            va = normalizeStatus(a.paymentStatus);
            vb = normalizeStatus(b.paymentStatus);
            break;
          default:
            va = a.bookingDate;
            vb = b.bookingDate;
        }

        return ascending
            ? Comparable.compare(va, vb)
            : Comparable.compare(vb, va);
      });
    });
  }

  // ================= BUILD =================
  @override
  Widget build(BuildContext context) {
    // Safety Fix #3: Listen to auth state changes to reset sales history on logout
    return BlocListener<CustomerAuthBloc, CustomerAuthState>(
      listener: (context, authState) {
        // Reset sales history on logout or when switching accounts
        if (authState is CustomerAuthUnauthenticated) {
          context.read<CustomerSalesHistoryBloc>().add(
            const ResetCustomerSalesHistory(),
          );
          setState(() {
            _transactions = [];
          });
        }
        // Also reset on new login to clear old data
        if (authState is CustomerAuthAuthenticated) {
          // Clear first, then reload with new user data
          setState(() {
            _transactions = [];
          });
        }
      },
      child: BlocConsumer<CustomerSalesHistoryBloc, CustomerSalesHistoryState>(
        listener: (context, state) {
          // Safety Fix #2: Filter transactions by logged-in customer ID
          if (state is CustomerSalesHistoryLoaded) {
            setState(() {
              _transactions = state.transactions; // ✅ jangan filter user lagi
            });

            _resetPage();
            _fadeController.forward(from: 0);
          }
          if (state is CustomerSalesHistoryError) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.message)));
          }
        },
        builder: (context, state) {
          if (state is CustomerSalesHistoryLoading) {
            return _buildLoading();
          }
          if (state is CustomerSalesHistoryError) {
            return _buildError(state.message);
          }

          return FadeTransition(
            opacity: _fadeAnimation,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isMobile = constraints.maxWidth < 700;
                return Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.grey.shade50, Colors.white],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildHeaderBar(isMobile: isMobile),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: () async => _loadTransactions(),
                          child: isMobile
                              ? _buildMobileList()
                              : _buildTableView(),
                        ),
                      ),
                      _buildPaginationBar(
                        isMobile: isMobile,
                      ), // ✅ tampil pagination
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  // ================= HEADER + SEARCH =================
  Widget _buildHeaderBar({required bool isMobile}) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 16, 16, isMobile ? 12 : 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade50],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: (v) {
              setState(() => _searchQuery = v.trim().toLowerCase());
              _resetPage(); // ✅
            },
            decoration: InputDecoration(
              hintText: 'Cari event / order / customer…',
              hintStyle: GoogleFonts.poppins(color: Colors.grey.shade500),
              prefixIcon: const Icon(Icons.search),

              suffixIconConstraints: const BoxConstraints(minWidth: 96),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_searchQuery.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                        _resetPage();
                      },
                    ),
                  IconButton(
                    tooltip: 'Refresh',
                    icon: const Icon(Icons.refresh),
                    onPressed: _loadTransactions,
                  ),
                ],
              ),

              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================= MOBILE LIST =================
  Widget _buildMobileList() {
    final items = _paginatedItems;

    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 60),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 64,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 12),
                Text(
                  'Belum ada pembelian tiket',
                  style: GoogleFonts.poppins(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _loadTransactions,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => _TransactionCard(
        transaction: items[i],
        onTap: () => _openDetail(items[i]),
        normalize: normalizeStatus,
      ),
    );
  }

  // ================= TABLE VIEW (TABLET + DESKTOP) =================
  Widget _buildTableView() {
    final items = _paginatedItems;

    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 60),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 64,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 12),
                Text(
                  'Belum ada pembelian tiket',
                  style: GoogleFonts.poppins(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _loadTransactions,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFmt = DateFormat('d MMM yyyy • HH:mm', 'id_ID');

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;

        // ✅ table minimal harus selebar layar (biar full)
        // kalau column total lebih lebar -> akan aktif horizontal scroll
        final minTableWidth = availableWidth; // FULL
        final contentMinWidth = 1100.0; // biar kolom enak (opsional)
        final tableWidth = (contentMinWidth > minTableWidth)
            ? contentMinWidth
            : minTableWidth;

        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          // ✅ HAPUS padding biar full mentok kiri kanan
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Column(
                children: [
                  // header table
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue.shade600, Colors.blue.shade800],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.table_chart_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Daftar Transaksi',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '$_totalItems data',
                          style: GoogleFonts.poppins(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ✅ Horizontal scroll ONLY kalau memang perlu
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: tableWidth),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: DataTable(
                          sortColumnIndex: _sortColumnIndex,
                          sortAscending: _sortAscending,
                          headingRowHeight: 52,
                          dataRowMinHeight: 56,
                          dataRowMaxHeight: 64,
                          headingTextStyle: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade800,
                            fontSize: 13,
                          ),
                          dataTextStyle: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.grey.shade800,
                          ),
                          headingRowColor: WidgetStatePropertyAll(
                            Colors.blue.shade50,
                          ),
                          columns: [
                            DataColumn(
                              label: const Text('Tanggal'),
                              onSort: (i, asc) => _onSort(0, asc),
                            ),
                            DataColumn(
                              label: const Text('Event'),
                              onSort: (i, asc) => _onSort(1, asc),
                            ),
                            DataColumn(
                              label: const Text('Nama'),
                              onSort: (i, asc) => _onSort(1, asc),
                            ),
                            DataColumn(
                              label: const Text('Total'),
                              numeric: true,
                              onSort: (i, asc) => _onSort(2, asc),
                            ),
                            DataColumn(
                              label: const Text('Status'),
                              onSort: (i, asc) => _onSort(3, asc),
                            ),
                            const DataColumn(label: Text('')),
                          ],
                          rows: List<DataRow>.generate(items.length, (index) {
                            final t = items[index];
                            final status = normalizeStatus(t.paymentStatus);

                            return DataRow(
                              color: WidgetStateProperty.resolveWith<Color?>((
                                states,
                              ) {
                                if (states.contains(WidgetState.hovered)) {
                                  return Colors.blue.withOpacity(0.06);
                                }
                                return index.isEven
                                    ? Colors.grey.shade50
                                    : null;
                              }),
                              cells: [
                                DataCell(
                                  Text(
                                    dateFmt.format(
                                      _toJakartaTime(t.bookingDate),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 280,
                                    child: Text(
                                      t.eventName,
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 280,
                                    child: Text(
                                      t.displayCustomerName,
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                      style: GoogleFonts.poppins(
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      currency.format(t.totalAmount),
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w700,
                                        color: Colors.blue.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(_StatusBadge(status: status)),
                                DataCell(
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: FilledButton.icon(
                                      onPressed: () => _openDetail(t),
                                      icon: const Icon(
                                        Icons.visibility_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Detail'),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ================= STATES =================
  Widget _buildLoading() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Shimmer.fromColors(
        baseColor: ShimmerWidgets.baseColor,
        highlightColor: ShimmerWidgets.highlightColor,
        child: Column(
          children: List.generate(
            3,
            (_) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ShimmerWidgets.customerTransactionCardShimmer(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.red.shade700),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _loadTransactions,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// MOBILE CARD
// =====================================================
class _TransactionCard extends StatelessWidget {
  final CustomerTransaction transaction;
  final VoidCallback onTap;
  final String Function(String) normalize;

  const _TransactionCard({
    required this.transaction,
    required this.onTap,
    required this.normalize,
  });

  static DateTime _toJakartaTime(DateTime utc) {
    final jakarta = tz.getLocation('Asia/Jakarta');
    return tz.TZDateTime.from(utc, jakarta);
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFmt = DateFormat('d MMM yyyy • HH:mm', 'id_ID');
    final status = normalize(transaction.paymentStatus);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.event, color: Colors.blue),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.eventName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: Colors.grey.shade900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dateFmt.format(_toJakartaTime(transaction.bookingDate)),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Order: ${(transaction.orderId ?? '-')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    currency.format(transaction.totalAmount),
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      color: Colors.blue.shade700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _StatusBadge(status: status),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================
// STATUS BADGE (PILL)
// =====================================================
class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    late Color bg;
    late Color fg;

    switch (status) {
      case 'Sudah Bayar':
        bg = Colors.green.shade100;
        fg = Colors.green.shade800;
        break;
      case 'Pending':
        bg = Colors.orange.shade100;
        fg = Colors.orange.shade800;
        break;
      case 'Gagal':
        bg = Colors.red.shade100;
        fg = Colors.red.shade800;
        break;
      case 'Kadaluarsa':
        bg = Colors.purple.shade100;
        fg = Colors.purple.shade800;
        break;
      default:
        bg = Colors.grey.shade200;
        fg = Colors.grey.shade700;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
