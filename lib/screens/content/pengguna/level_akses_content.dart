// lib/screens/content/pengguna/level_akses_content.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class LevelAksesContent extends StatefulWidget {
  const LevelAksesContent({super.key});

  @override
  State<LevelAksesContent> createState() => _LevelAksesContentState();
}

class _LevelAksesContentState extends State<LevelAksesContent> {
  late List<Map<String, dynamic>> filteredRoles;
  int? sortColumnIndex;
  bool isAscending = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    filteredRoles = List.of(dummyRoles);
    _searchController.addListener(_filterRoles);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Data Dummy
  final List<Map<String, dynamic>> dummyRoles = [
    {'no': 1, 'code': 'Administrator', 'name': 'Administrator'},
    {'no': 2, 'code': 'Kasir', 'name': 'Kasir'},
    {'no': 4, 'code': 'SUPERADMIN', 'name': 'SUPERADMIN'},
    {'no': 3, 'code': 'No Role', 'name': 'No Role'},
    {'no': 6, 'code': 'F&A', 'name': 'Finance and Accounting'},
    {'no': 7, 'code': 'Viewer', 'name': 'Owner'},
  ];

  void _filterRoles() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      filteredRoles = dummyRoles.where((role) {
        return role['name'].toString().toLowerCase().contains(query) ||
            role['code'].toString().toLowerCase().contains(query);
      }).toList();
    });
  }

  void onSort(int columnIndex, bool ascending) {
    setState(() {
      sortColumnIndex = columnIndex;
      isAscending = ascending;
      filteredRoles.sort((a, b) {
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
        final bool isDesktop = constraints.maxWidth > 800;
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

  // --- WIDGET DESKTOP DENGAN DESAIN BARU ---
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
          // 1. Header dengan layout yang lebih seimbang
          Row(
            children: [
              Text(
                'Role Management',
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
                    hintText: 'Cari Role Name atau Code...',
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
                label: const Text('Add Role'),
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
    // ... kode mobile view tidak ada perubahan ...
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                'Role Management',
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
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              tooltip: 'Add Role',
            ),
          ],
        ),
        const SizedBox(height: 24),
        Column(
          children: filteredRoles
              .map(
                (role) => Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: _RoleCard(role: role),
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
        // -- STYLING TABEL YANG LEBIH ELEGAN --
        headingRowColor: MaterialStateProperty.all(
          Colors.transparent,
        ), // Header transparan
        headingTextStyle: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
          fontSize: 14,
        ),
        dataRowHeight: 60, // Baris lebih tinggi agar tidak sesak
        dataRowColor: MaterialStateProperty.resolveWith<Color?>((
          Set<MaterialState> states,
        ) {
          if (states.contains(MaterialState.hovered))
            return Colors.grey.shade100;
          return Colors.transparent; // Baris transparan
        }),
        dividerThickness: 0, // Hapus garis pemisah default
        columns: [
          DataColumn(label: const Text('NO'), onSort: onSort, numeric: true),
          DataColumn(label: const Text('ROLE CODE'), onSort: onSort),
          DataColumn(label: const Text('ROLE NAME'), onSort: onSort),
          const DataColumn(label: Text('ACTIONS')),
        ],
        rows: filteredRoles
            .map(
              (role) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      role['no'].toString(),
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(Text(role['code'], style: GoogleFonts.poppins())),
                  DataCell(Text(role['name'], style: GoogleFonts.poppins())),
                  DataCell(
                    Row(
                      children: [
                        Tooltip(
                          message: 'Edit Role',
                          child: IconButton(
                            icon: const Icon(
                              Icons.edit_rounded,
                              size: 20,
                              color: Colors.blueGrey,
                            ),
                            onPressed: () {},
                          ),
                        ),
                        Tooltip(
                          message: 'Delete Role',
                          child: IconButton(
                            icon: const Icon(
                              Icons.delete_rounded,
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

class _RoleCard extends StatelessWidget {
  final Map<String, dynamic> role;
  const _RoleCard({required this.role});

  @override
  Widget build(BuildContext context) {
    // ... kode _RoleCard tidak ada perubahan ...
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    role['name'],
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Code: ${role['code']}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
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
      ),
    );
  }
}
