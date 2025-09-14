import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class KategoriEventContent extends StatelessWidget {
  const KategoriEventContent({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, String>> kategori = [
      {"kode": "D001", "nama": "Dinoland"},
      {"kode": "F001", "nama": "FUNDERLAND"},
      {"kode": "S001", "nama": "SNOWLAND"},
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 600;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(isMobile),
              const SizedBox(height: 20),
              isMobile
                  ? _buildMobileList(kategori)
                  // Kirim constraints ke widget tabel agar tahu lebar minimalnya
                  : _buildStylishDesktopTable(kategori, constraints),
            ],
          ),
        );
      },
    );
  }

  /// Widget header halaman yang sudah responsif
  Widget _buildHeader(bool isMobile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          "Kategori Event",
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        if (isMobile)
          ElevatedButton(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              padding: const EdgeInsets.all(12),
            ),
            child: const Icon(Icons.add, size: 24),
          )
        else
          ElevatedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.add, size: 18),
            label: const Text("Tambah Kategori"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
      ],
    );
  }

  /// Widget untuk daftar kategori di layar mobile
  Widget _buildMobileList(List<Map<String, String>> kategori) {
    return Column(
      children: kategori.map((data) {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.orange.shade100,
              child: const Icon(Icons.category, color: Colors.orange),
            ),
            title: Text(data["nama"] ?? "", style: GoogleFonts.poppins()),
            subtitle: Text(
              "Kode: ${data["kode"]}",
              style: GoogleFonts.poppins(),
            ),
            trailing: Wrap(
              spacing: 0,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.orange),
                  onPressed: () {},
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () {},
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  /// Widget untuk tabel yang SEKARANG SUDAH SAMA DENGAN HALAMAN LOKASI (RESPONSIVE)
  Widget _buildStylishDesktopTable(
    List<Map<String, String>> kategori,
    BoxConstraints constraints,
  ) {
    final headerStyle = GoogleFonts.poppins(
      fontWeight: FontWeight.w600,
      color: Colors.black87,
      fontSize: 14,
    );
    final cellStyle = GoogleFonts.poppins(fontSize: 14);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      elevation: 3,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // === Header Tabel Kustom ===
              Container(
                color: Colors.grey.shade100,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    SizedBox(width: 50, child: Text("No", style: headerStyle)),
                    SizedBox(
                      width: 150,
                      child: Text("Kode Kategori", style: headerStyle),
                    ),
                    SizedBox(
                      width: 300,
                      child: Text("Nama Kategori", style: headerStyle),
                    ),
                    SizedBox(
                      width: 100,
                      child: Text("Aksi", style: headerStyle),
                    ),
                  ],
                ),
              ),

              // === Baris-baris Data ===
              ...kategori.asMap().entries.map((entry) {
                final index = entry.key;
                final data = entry.value;
                final isLastItem = index == kategori.length - 1;

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    border: isLastItem
                        ? null
                        : Border(
                            bottom: BorderSide(color: Colors.grey.shade200),
                          ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 50,
                        child: Text('${index + 1}', style: cellStyle),
                      ),
                      SizedBox(
                        width: 150,
                        child: Text(data['kode'] ?? '', style: cellStyle),
                      ),
                      SizedBox(
                        width: 300,
                        child: Text(data['nama'] ?? '', style: cellStyle),
                      ),
                      SizedBox(
                        width: 100,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.edit,
                                color: Colors.orange,
                              ),
                              onPressed: () {},
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
