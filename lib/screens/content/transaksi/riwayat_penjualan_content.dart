// lib/screens/content/transaksi/riwayat_penjualan_content.dart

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
import 'package:shimmer/shimmer.dart';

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
    return TextField(
      controller: controller,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari kasir, telepon, atau event...',
        prefixIcon: Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: const Icon(Icons.search),
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
        suffixIcon: isLoading
            ? Container(
                width: 20,
                height: 20,
                padding: const EdgeInsets.all(2),
                child: const CircularProgressIndicator(strokeWidth: 2),
              )
            : controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear),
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
      style: const TextStyle(fontSize: 14),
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

    // Get logged-in user information
    final authState = context.read<AuthBloc>().state;

    if (authState is AuthAuthenticated) {}

    // Initial load without filters
    _loadTransactionsWithFilters();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _applyFilters() {
    final query = searchQuery.trim();
    // Only search if query is at least 2 characters or empty (to clear search)
    if (query.isEmpty || query.length >= 2) {
      _loadTransactionsWithFilters(
        searchQuery: query.isEmpty ? null : query,
        dateRange: selectedDateRange,
      );
    }
  }

  void _searchTransactions(String query) {
    // Update local search query for API calls
    searchQuery = query;

    // Cancel previous timer
    _searchDebounceTimer?.cancel();

    // Set loading state immediately for better UX
    setState(() {
      _isSearchLoading = true;
    });

    // Set new timer for debounced search
    _searchDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      _applyFilters();
    });
  }

  void _loadTransactionsWithFilters({
    String? searchQuery,
    DateTimeRange? dateRange,
  }) {
    // Get logged-in user information
    final authState = context.read<AuthBloc>().state;
    String? currentUserName;
    String? currentUserPhone;

    if (authState is AuthAuthenticated) {
      currentUserName = authState.user.name;
      currentUserPhone = authState.user.phone;

      // For cashier roles, filter transactions to only show their own transactions
      if (authState.user.role.name.toLowerCase() == 'kasir') {
        // Cashier should only see their own transactions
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

    // For superadmin, load ALL transactions from all customers
    // Remove user-specific filtering - superadmin sees everything
    // Use booking data instead of sales history - this will be handled in the bloc
    context.read<SalesHistoryBloc>().add(
      LoadSalesHistory(
        currentUserName: null, // Don't filter by user - superadmin sees all
        currentUserPhone: null, // Don't filter by user - superadmin sees all
        searchQuery: searchQuery,
        startDate: dateRange?.start,
        endDate: dateRange?.end,
      ),
    );
  }

  void onSort(int columnIndex, bool ascending) {
    setState(() {
      sortColumnIndex = columnIndex;
      isAscending = ascending;
      transactions.sort((a, b) {
        dynamic valueA, valueB;
        switch (columnIndex) {
          case 0: // Date
            valueA = a.transactionDate;
            valueB = b.transactionDate;
            break;
          case 1: // Cashier
            valueA = a.cashierName ?? '';
            valueB = b.cashierName ?? '';
            break;
          case 2: // Amount
            valueA = a.grandTotal;
            valueB = b.grandTotal;
            break;
          case 3: // Status
            valueA = a.paymentStatus;
            valueB = b.paymentStatus;
            break;
          default:
            valueA = a.transactionDate;
            valueB = b.transactionDate;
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
    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (state is SalesHistoryError) {
          setState(() {
            _isSearchLoading = false;
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        } else if (state is SalesHistoryLoaded) {
          setState(() {
            _isSearchLoading = false;
          });
        } else if (state is SalesDetailLoaded) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Detail view will be implemented')),
          );
        }
      },
      child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
        builder: (context, state) {
          if (state is SalesHistoryLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is SalesHistoryLoaded) {
            transactions = state.transactions;
            // Sort transactions by date (newest first)
            transactions.sort(
              (a, b) => b.transactionDate.compareTo(a.transactionDate),
            );
            filteredTransactions = List.from(
              transactions,
            ); // Backend already filtered
          } else if (state is SalesHistoryError) {
          } else {}

          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth > 900;

              return Column(
                children: [
                  // Move search outside of scrollable area for desktop
                  if (isDesktop)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 16,
                      ),
                      child: _buildFilterAndSearch(),
                    ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        // Refresh with current filters
                        _loadTransactionsWithFilters(
                          searchQuery: searchQuery,
                          dateRange: selectedDateRange,
                        );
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
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildDesktopCardWithoutFilters() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Histori Penjualan',
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  icon: Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: const Icon(
                      Icons.download_for_offline_outlined,
                      size: 18,
                    ),
                  ),
                  label: const Text('Export'),
                  onPressed: () => _showExportDialog(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          filteredTransactions.isEmpty
              ? _buildDesktopEmptyState()
              : _buildDesktopTable(filteredTransactions),
        ],
      ),
    );
  }

  // --- PERBAIKAN DI SINI ---
  Widget _buildMobileView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Judul dan tombol Export sekarang ada di dalam Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                'Histori Penjualan',
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton.icon(
              icon: Shimmer.fromColors(
                baseColor: Colors.grey[300]!,
                highlightColor: Colors.grey[100]!,
                child: const Icon(
                  Icons.download_for_offline_outlined,
                  size: 18,
                ),
              ),
              label: const Text('Export'),
              onPressed: () => _showExportDialog(context),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _buildFilterAndSearch(),
        const SizedBox(height: 32),
        filteredTransactions.isEmpty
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
                        'Belum ada transaksi terbaru',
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
                children: filteredTransactions.map((transaction) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: _TransactionCard(transaction: transaction),
                  );
                }).toList(),
              ),
      ],
    );
  }

  Widget _buildFilterAndSearch() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pilih Range Tanggal',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () async {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                        initialDateRange:
                            selectedDateRange ??
                            DateTimeRange(
                              start: DateTime.now().subtract(
                                const Duration(days: 30),
                              ),
                              end: DateTime.now(),
                            ),
                      );
                      if (picked != null) {
                        setState(() {
                          selectedDateRange = picked;
                        });
                        // Reload data with date filter
                        _loadTransactionsWithFilters(
                          searchQuery: searchQuery,
                          dateRange: picked,
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: const Icon(
                              Icons.calendar_today,
                              color: Colors.grey,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              selectedDateRange != null
                                  ? '${DateFormat('MMM dd, yyyy').format(selectedDateRange!.start)} - ${DateFormat('MMM dd, yyyy').format(selectedDateRange!.end)}'
                                  : 'Pilih Range Tanggal',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: selectedDateRange != null
                                    ? Colors.black
                                    : Colors.grey[600],
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              flex: 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cari Transaksi',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _SearchField(
                    controller: _searchController,
                    onSearchChanged: _searchTransactions,
                    isLoading: _isSearchLoading,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDecorativeDot(Color color) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: color.withOpacity(0.3),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Cute animated receipt icon - larger for desktop
          Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade100, Colors.purple.shade100],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  // ignore: deprecated_member_use
                  color: Colors.blue.shade200.withOpacity(0.4),
                  blurRadius: 25,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Icon(
              Icons.receipt_long_outlined,
              size: 75,
              color: Colors.blue.shade600,
            ),
          ),
          const SizedBox(height: 32),
          Text(
            '🎫 Belum Ada Transaksi',
            style: GoogleFonts.poppins(
              color: Colors.grey.shade700,
              fontSize: 24,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          // Fun decorative elements - more for desktop
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildDecorativeDot(Colors.blue.shade200),
              const SizedBox(width: 12),
              _buildDecorativeDot(Colors.purple.shade200),
              const SizedBox(width: 12),
              _buildDecorativeDot(Colors.pink.shade200),
              const SizedBox(width: 12),
              _buildDecorativeDot(Colors.green.shade200),
              const SizedBox(width: 12),
              _buildDecorativeDot(Colors.orange.shade200),
            ],
          ),
        ],
      ),
    );
  }

  void _showExportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Export Data Penjualan"),
        content: const Text("Pilih format file yang ingin di-export:"),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                icon: Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: const Icon(Icons.picture_as_pdf, color: Colors.white),
                ),
                label: const Text("PDF"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _exportToPDF();
                },
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: const Icon(Icons.table_chart, color: Colors.white),
                ),
                label: const Text("Excel"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _exportToExcel();
                },
              ),
            ],
          ),
          SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Batal"),
          ),
        ],
      ),
    );
  }

  Future<void> _exportToPDF() async {
    try {
      final pdf = pw.Document();

      // Add title page
      pdf.addPage(
        pw.Page(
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
                pw.SizedBox(height: 20),
                pw.Text(
                  'Tanggal Export: ${DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(DateTime.now())}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                pw.Text(
                  'Total Transaksi: ${filteredTransactions.length}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                if (selectedDateRange != null) ...[
                  pw.Text(
                    'Periode: ${DateFormat('dd/MM/yyyy').format(selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(selectedDateRange!.end)}',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                ],
                pw.SizedBox(height: 20),
              ],
            );
          },
        ),
      );

      // Add data table
      final headers = ['No', 'Tanggal', 'Kasir', 'Total', 'Status'];
      final data = filteredTransactions.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final transaction = entry.value;
        return [
          index.toString(),
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(transaction.transactionDate),
          transaction.cashierName ?? '',
          NumberFormat.currency(
            locale: 'id_ID',
            symbol: 'Rp ',
            decimalDigits: 0,
          ).format(transaction.totalAmount),
          transaction.paymentStatus,
        ];
      }).toList();

      pdf.addPage(
        pw.Page(
          build: (pw.Context context) {
            // ignore: deprecated_member_use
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

      // Save and share
      final output = await getTemporaryDirectory();
      final file = File(
        '${output.path}/laporan_penjualan_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
      );
      await file.writeAsBytes(await pdf.save());

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Tiket');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ PDF berhasil di-export')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Gagal export PDF: $e')));
      }
    }
  }

  Future<void> _exportToExcel() async {
    try {
      // Create CSV content
      final csvData = StringBuffer();

      // Add headers
      csvData.writeln(
        'No,Tanggal Transaksi,Kasir,Total Pembayaran,Status Pembayaran',
      );

      // Add data
      for (var i = 0; i < filteredTransactions.length; i++) {
        final transaction = filteredTransactions[i];
        final row = [
          (i + 1).toString(),
          DateFormat(
            'dd/MM/yyyy HH:mm',
            'id_ID',
          ).format(transaction.transactionDate),
          transaction.cashierName ?? '',
          transaction.grandTotal.toString(),
          transaction.paymentStatus,
        ];
        csvData.writeln(
          row.map((cell) => '"${(cell).replaceAll('"', '""')}"').join(','),
        );
      }

      // Save and share as CSV (Excel can open CSV files)
      final output = await getTemporaryDirectory();
      final file = File(
        '${output.path}/laporan_penjualan_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv',
      );
      await file.writeAsString(csvData.toString());

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Laporan Penjualan Tiket');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Excel (CSV) berhasil di-export')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Gagal export Excel: $e')));
      }
    }
  }

  Widget _buildDesktopTable(List<Transaction> transactions) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMM yyyy, HH:mm', 'id_ID');

    // Helper function to convert UTC to Jakarta time

    return SizedBox(
      width: double.infinity,
      child: DataTable(
        sortColumnIndex: sortColumnIndex,
        sortAscending: isAscending,
        columns: [
          DataColumn(label: const Text('Tanggal Transaksi'), onSort: onSort),
          DataColumn(label: const Text('Kasir'), onSort: onSort),
          DataColumn(
            label: const Text('Grand Total'),
            onSort: onSort,
            numeric: true,
          ),
          DataColumn(label: const Text('Status'), onSort: onSort),
          const DataColumn(label: Text('Actions')),
        ],
        rows: transactions
            .map(
              (transaction) => DataRow(
                cells: [
                  DataCell(
                    Text(dateFormatter.format(transaction.transactionDate)),
                  ),
                  DataCell(Text(transaction.cashierName ?? '')),
                  DataCell(
                    Text(
                      currencyFormatter.format(transaction.grandTotal),
                      style: TextStyle(
                        decoration:
                            (transaction.paymentStatus.toLowerCase() ==
                                    'lunas' ||
                                transaction.paymentStatus.toLowerCase() ==
                                    'paid' ||
                                transaction.paymentStatus.toLowerCase() ==
                                    'sudah bayar')
                            ? null
                            : TextDecoration.lineThrough,
                        decorationColor: Colors.red,
                        decorationThickness: 2,
                      ),
                    ),
                  ),
                  DataCell(_StatusBadge(status: transaction.paymentStatus)),
                  DataCell(
                    IconButton(
                      icon: Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        child: const Icon(Icons.visibility_outlined),
                      ),
                      onPressed: () {
                        // Check if user is admin/superadmin
                        final authState = context.read<AuthBloc>().state;
                        if (authState is AuthAuthenticated) {
                          // Admin/Superadmin can access all sales details
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => BlocProvider.value(
                                value: context.read<SalesHistoryBloc>(),
                                child: SalesDetailScreen(
                                  salesId: transaction.id,
                                ),
                              ),
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Akses ditolak: Hanya admin yang dapat melihat detail penjualan',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}

class _TransactionCard extends StatelessWidget {
  final Transaction transaction;
  const _TransactionCard({required this.transaction});

  // Helper function to convert UTC to Jakarta time
  DateTime toJakartaTime(DateTime utcDate) {
    // Backend already sends Jakarta time, just return as is
    return utcDate;
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.cashierName ?? '',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dateFormatter.format(transaction.transactionDate),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      currencyFormatter.format(transaction.grandTotal),
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).primaryColorDark,
                        decoration:
                            (transaction.paymentStatus.toLowerCase() ==
                                    'lunas' ||
                                transaction.paymentStatus.toLowerCase() ==
                                    'paid' ||
                                transaction.paymentStatus.toLowerCase() ==
                                    'sudah bayar')
                            ? null
                            : TextDecoration.lineThrough,
                        decorationColor: Colors.red,
                        decorationThickness: 2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _StatusBadge(status: transaction.paymentStatus),
                  ],
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: Icon(
                      Icons.visibility_outlined,
                      color: Colors.blue[600],
                    ),
                  ),
                  onPressed: () {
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
                ),
              ],
            ),
          ],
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
    IconData? icon;
    String displayText;

    switch (status.toLowerCase()) {
      case 'lunas':
      case 'paid':
      case 'sudah bayar':
        backgroundColor = const Color(0xFFE8F5E8); // Light green background
        textColor = const Color(0xFF2E7D32); // Dark green text
        icon = Icons.check_circle;
        displayText = 'Lunas';
        break;
      case 'pending':
      case 'menunggu':
      case 'belum bayar':
        backgroundColor = const Color(0xFFFFF3E0); // Light orange background
        textColor = const Color(0xFFEF6C00); // Dark orange text
        icon = Icons.schedule;
        displayText = 'Pending';
        break;
      case 'batal':
      case 'cancelled':
      case 'dibatalkan':
        backgroundColor = const Color(0xFFFFEBEE); // Light red background
        textColor = const Color(0xFFC62828); // Dark red text
        icon = Icons.cancel;
        displayText = 'Batal';
        break;
      case 'processing':
      case 'diproses':
        backgroundColor = const Color(0xFFE3F2FD); // Light blue background
        textColor = const Color(0xFF1565C0); // Dark blue text
        icon = Icons.hourglass_empty;
        displayText = 'Diproses';
        break;
      case 'failed':
      case 'gagal':
        backgroundColor = const Color(0xFFFCE4EC); // Light pink background
        textColor = const Color(0xFFAD1457); // Dark pink text
        icon = Icons.error;
        displayText = 'Gagal';
        break;
      default:
        backgroundColor = const Color(0xFFF5F5F5); // Light grey background
        textColor = const Color(0xFF616161); // Dark grey text
        icon = Icons.help_outline;
        displayText = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        // ignore: deprecated_member_use
        border: Border.all(color: textColor.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: textColor.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...[
            Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: Icon(icon, size: 14, color: textColor),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            displayText,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textColor,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
