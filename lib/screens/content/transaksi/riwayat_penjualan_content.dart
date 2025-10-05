// lib/screens/content/transaksi/riwayat_penjualan_content.dart

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:spreadsheet_decoder/spreadsheet_decoder.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/sales_event.dart';
import 'package:funderland_indonesia/screens/content/transaksi/sales_detail_screen.dart';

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
        prefixIcon: const Icon(Icons.search),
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
  late List<SalesEvent> transactions;
  late List<SalesEvent> filteredTransactions;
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
    String? currentUserName;
    String? currentUserPhone;

    if (authState is AuthAuthenticated) {
      currentUserName = authState.user.name;
      currentUserPhone = authState.user.phone;
      print(
        'RiwayatPenjualanContent: Using logged-in user - Name: $currentUserName, Phone: $currentUserPhone',
      );
    }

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
    }

    context.read<SalesHistoryBloc>().add(
      LoadSalesHistory(
        currentUserName: currentUserName,
        currentUserPhone: currentUserPhone,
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
            valueA = a.bookingDate;
            valueB = b.bookingDate;
            break;
          case 1: // Cashier
            valueA = a.cashierName;
            valueB = b.cashierName;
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
          // TODO: Navigate to detail view
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Detail view will be implemented')),
          );
        }
      },
      child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
        builder: (context, state) {
          print('RiwayatPenjualanContent: Current state: ${state.runtimeType}');
          if (state is SalesHistoryLoading) {
            print('RiwayatPenjualanContent: Showing loading indicator');
            return const Center(child: CircularProgressIndicator());
          }

          if (state is SalesHistoryLoaded) {
            transactions = state.salesEvents;
            filteredTransactions = List.from(
              transactions,
            ); // Backend already filtered
            print(
              'RiwayatPenjualanContent: Loaded ${transactions.length} transactions',
            );
          } else if (state is SalesHistoryError) {
            print('RiwayatPenjualanContent: Error state: ${state.message}');
          } else {
            print('RiwayatPenjualanContent: Other state: ${state.runtimeType}');
          }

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

  Widget _buildDesktopCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min, // Don't expand to fill available space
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
                  icon: const Icon(
                    Icons.download_for_offline_outlined,
                    size: 18,
                  ),
                  label: const Text('Export'),
                  onPressed: () {},
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: _buildFilterAndSearch(),
          ),
          _buildDesktopTable(filteredTransactions),
        ],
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
                  icon: const Icon(
                    Icons.download_for_offline_outlined,
                    size: 18,
                  ),
                  label: const Text('Export'),
                  onPressed: () => _showExportDialog(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          _buildDesktopTable(filteredTransactions),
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
              icon: const Icon(Icons.download_for_offline_outlined, size: 18),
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
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 48,
                        color: Colors.grey.shade400,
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
                          const Icon(
                            Icons.calendar_today,
                            color: Colors.grey,
                            size: 20,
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
                icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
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
                icon: const Icon(Icons.table_chart, color: Colors.white),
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
          ).format(transaction.bookingDate),
          transaction.cashierName,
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
          ).format(transaction.bookingDate),
          transaction.cashierName,
          transaction.totalAmount.toString(),
          transaction.paymentStatus,
        ];
        csvData.writeln(
          row.map((cell) => '"${cell.replaceAll('"', '""')}"').join(','),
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

  Widget _buildDesktopTable(List<SalesEvent> transactions) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMM yyyy, HH:mm', 'id_ID');

    // Helper function to convert UTC to Jakarta time
    DateTime toJakartaTime(DateTime utcDate) {
      return utcDate.toLocal().add(const Duration(hours: 7));
    }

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
                    Text(
                      dateFormatter.format(
                        toJakartaTime(transaction.bookingDate),
                      ),
                    ),
                  ),
                  DataCell(Text(transaction.cashierName)),
                  DataCell(
                    Text(currencyFormatter.format(transaction.totalAmount)),
                  ),
                  DataCell(_StatusBadge(status: transaction.paymentStatus)),
                  DataCell(
                    IconButton(
                      icon: const Icon(Icons.visibility_outlined),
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
  final SalesEvent transaction;
  const _TransactionCard({required this.transaction});

  // Helper function to convert UTC to Jakarta time
  DateTime toJakartaTime(DateTime utcDate) {
    return utcDate.toLocal().add(const Duration(hours: 7));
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
                  Text(
                    transaction.cashierName,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dateFormatter.format(
                      toJakartaTime(transaction.bookingDate),
                    ),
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
                      currencyFormatter.format(transaction.totalAmount),
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).primaryColorDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _StatusBadge(status: transaction.paymentStatus),
                  ],
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    Icons.visibility_outlined,
                    color: Colors.blue[600],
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
    switch (status.toLowerCase()) {
      case 'lunas':
        backgroundColor = Colors.green;
        textColor = Colors.green.shade300;
        break;
      case 'pending':
        backgroundColor = Colors.orange.shade100;
        textColor = Colors.orange.shade800;
        break;
      case 'batal':
        backgroundColor = Colors.red.shade100;
        textColor = Colors.red.shade800;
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
