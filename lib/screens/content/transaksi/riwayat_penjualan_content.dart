// lib/screens/content/transaksi/riwayat_penjualan_content.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class RiwayatPenjualanContent extends StatefulWidget {
  const RiwayatPenjualanContent({super.key});

  @override
  State<RiwayatPenjualanContent> createState() =>
      _RiwayatPenjualanContentState();
}

class _RiwayatPenjualanContentState extends State<RiwayatPenjualanContent> {
  late List<Map<String, dynamic>> transactions;
  int? sortColumnIndex;
  bool isAscending = true;

  @override
  void initState() {
    super.initState();
    transactions = List.of(dummyTransactions);
  }

  // Data Dummy
  final List<Map<String, dynamic>> dummyTransactions = [
    {
      'date': DateTime(2025, 9, 15, 10, 30),
      'cashierName': 'RIKA',
      'amount': 60000.0,
      'status': 'Lunas',
    },
    {
      'date': DateTime(2025, 9, 15, 11, 05),
      'cashierName': 'RIKA',
      'amount': 210000.0,
      'status': 'Lunas',
    },
    {
      'date': DateTime(2025, 9, 15, 11, 15),
      'cashierName': 'FITRI HANDAYANI',
      'amount': 75000.0,
      'status': 'Lunas',
    },
    {
      'date': DateTime(2025, 9, 15, 14, 00),
      'cashierName': 'FITRI HANDAYANI',
      'amount': 75000.0,
      'status': 'Pending',
    },
    {
      'date': DateTime(2025, 9, 15, 15, 45),
      'cashierName': 'RIKA',
      'amount': 120000.0,
      'status': 'Batal',
    },
  ];

  void onSort(int columnIndex, bool ascending) {
    setState(() {
      sortColumnIndex = columnIndex;
      isAscending = ascending;
      transactions.sort((a, b) {
        // A more robust sort would handle different data types explicitly
        final valueA = a.values.toList()[columnIndex];
        final valueB = b.values.toList()[columnIndex];
        return ascending
            ? Comparable.compare(valueA, valueB)
            : Comparable.compare(valueB, valueA);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 900;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            vertical: 24,
            horizontal: isDesktop ? 40 : 24,
          ),
          child: isDesktop ? _buildDesktopCard() : _buildMobileView(),
        );
      },
    );
  }

  Widget _buildDesktopCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          _buildDesktopTable(transactions),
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
              onPressed: () {
                // Aksi export untuk mobile
              },
            ),
          ],
        ),
        const SizedBox(height: 24),
        _buildFilterAndSearch(),
        const SizedBox(height: 32),
        Column(
          children: transactions.map((transaction) {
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
    return Wrap(
      spacing: 20,
      runSpacing: 20,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pilih Range Tanggal',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[700]),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () {},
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
                        'Sep 15, 2025 - Sep 15, 2025',
                        style: GoogleFonts.poppins(fontSize: 16),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cari Kasir',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[700]),
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: InputDecoration(
                hintText: 'Nama kasir...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDesktopTable(List<Map<String, dynamic>> transactions) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('d MMM yyyy, HH:mm', 'id_ID');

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
                  DataCell(Text(dateFormatter.format(transaction['date']))),
                  DataCell(Text(transaction['cashierName'])),
                  DataCell(
                    Text(currencyFormatter.format(transaction['amount'])),
                  ),
                  DataCell(_StatusBadge(status: transaction['status'])),
                  DataCell(
                    IconButton(
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: () {},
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
  final Map<String, dynamic> transaction;
  const _TransactionCard({required this.transaction});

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
                    transaction['cashierName'],
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dateFormatter.format(transaction['date']),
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
                      currencyFormatter.format(transaction['amount']),
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).primaryColorDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _StatusBadge(status: transaction['status']),
                  ],
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    Icons.visibility_outlined,
                    color: Colors.blue[600],
                  ),
                  onPressed: () {},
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
        backgroundColor = Colors.green.shade100;
        textColor = Colors.green.shade800;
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
