// lib/screens/content/pengguna/hak_akses_content.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class HakAksesContent extends StatefulWidget {
  const HakAksesContent({super.key});

  @override
  State<HakAksesContent> createState() => _HakAksesContentState();
}

class _HakAksesContentState extends State<HakAksesContent> {
  late List<Map<String, dynamic>> filteredUsers;
  int? sortColumnIndex;
  bool isAscending = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    filteredUsers = List.of(dummyUsers);
    _searchController.addListener(_filterUsers);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Data Dummy
  final List<Map<String, dynamic>> dummyUsers = [
    {
      'no': 14,
      'name': 'Abdul Khalid Hasibuan',
      'username': 'abdul',
      'role': 'Administrator',
      'location': 'N/A',
    },
    {
      'no': 75,
      'name': 'adelina',
      'username': 'adelina',
      'role': 'Kasir',
      'location': 'N/A',
    },
    {
      'no': 10,
      'name': 'admin',
      'username': 'admin',
      'role': 'Administrator',
      'location': 'N/A',
    },
    {
      'no': 36,
      'name': 'ainun',
      'username': 'ainunmardiah',
      'role': 'Finance and Accounting',
      'location': 'N/A',
    },
    {
      'no': 166,
      'name': 'angelita',
      'username': 'angelita',
      'role': 'Administrator',
      'location': 'N/A',
    },
    {
      'no': 49,
      'name': 'April',
      'username': 'April',
      'role': 'Kasir',
      'location': 'N/A',
    },
    {
      'no': 12,
      'name': 'Ardi',
      'username': 'ardi',
      'role': 'SUPERADMIN',
      'location': 'N/A',
    },
    {
      'no': 203,
      'name': 'ariel',
      'username': 'ariel',
      'role': 'Kasir',
      'location': 'N/A',
    },
  ];

  void _filterUsers() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      filteredUsers = dummyUsers.where((user) {
        return user['name'].toString().toLowerCase().contains(query) ||
            user['username'].toString().toLowerCase().contains(query) ||
            user['role'].toString().toLowerCase().contains(query);
      }).toList();
    });
  }

  void onSort(int columnIndex, bool ascending) {
    setState(() {
      sortColumnIndex = columnIndex;
      isAscending = ascending;
      filteredUsers.sort((a, b) {
        if (columnIndex == 0) {
          final valueA = a['no'] as int;
          final valueB = b['no'] as int;
          return ascending
              ? valueA.compareTo(valueB)
              : valueB.compareTo(valueA);
        }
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
        final bool isDesktop = constraints.maxWidth > 950;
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
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'User Management',
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: 280,
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari pengguna...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add User'),
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildDesktopTable(),
        ],
      ),
    );
  }

  Widget _buildMobileView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'User Management',
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton.filled(
              icon: const Icon(Icons.add),
              onPressed: () {},
              style: IconButton.styleFrom(
                backgroundColor: Colors.blue.shade700,
                foregroundColor: Colors.white,
              ),
              tooltip: 'Add User',
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Cari pengguna...',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Column(
          children: filteredUsers
              .map(
                (user) => Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: _UserCard(user: user),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildDesktopTable() {
    return SizedBox(
      width: double.infinity,
      child: DataTable(
        sortColumnIndex: sortColumnIndex,
        sortAscending: isAscending,
        headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
        headingTextStyle: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
          fontSize: 14,
        ),
        dataRowHeight: 60,
        dataRowColor: MaterialStateProperty.resolveWith<Color?>((states) {
          if (states.contains(MaterialState.hovered))
            return Colors.grey.shade100;
          return Colors.transparent;
        }),
        columns: [
          DataColumn(label: const Text('NO'), onSort: onSort, numeric: true),
          DataColumn(label: const Text('NAMA'), onSort: onSort),
          DataColumn(label: const Text('USERNAME'), onSort: onSort),
          DataColumn(label: const Text('ROLES'), onSort: onSort),
          DataColumn(label: const Text('LOKASI'), onSort: onSort),
          const DataColumn(label: Text('AKSI')),
        ],
        rows: filteredUsers
            .map(
              (user) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      user['no'].toString(),
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(Text(user['name'], style: GoogleFonts.poppins())),
                  DataCell(
                    Text(user['username'], style: GoogleFonts.poppins()),
                  ),
                  DataCell(Text(user['role'], style: GoogleFonts.poppins())),
                  DataCell(
                    Text(user['location'], style: GoogleFonts.poppins()),
                  ),
                  DataCell(
                    Row(
                      children: [
                        Tooltip(
                          message: 'Edit User',
                          child: IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 20,
                              color: Colors.blueGrey,
                            ),
                            onPressed: () {},
                          ),
                        ),
                        Tooltip(
                          message: 'Delete User',
                          child: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                              size: 20,
                            ),
                            onPressed: () {},
                          ),
                        ),
                      ],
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

// --- WIDGET CARD DENGAN PERBAIKAN OVERFLOW ---
class _UserCard extends StatelessWidget {
  final Map<String, dynamic> user;
  const _UserCard({required this.user});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user['name'],
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user['username'],
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: Colors.blueGrey,
                  ),
                  onPressed: () {},
                  tooltip: 'Edit',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                  onPressed: () {},
                  tooltip: 'Delete',
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                Icon(Icons.security, size: 16, color: Colors.grey.shade700),
                const SizedBox(width: 8),
                Text(
                  "Role:",
                  style: GoogleFonts.poppins(color: Colors.grey.shade700),
                ),
                const SizedBox(width: 4),
                // PERBAIKAN DI SINI: Bungkus dengan Expanded
                Expanded(
                  child: Text(
                    user['role'],
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    overflow: TextOverflow
                        .ellipsis, // Tambahkan ini agar ada titik-titik jika masih terlalu panjang
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
