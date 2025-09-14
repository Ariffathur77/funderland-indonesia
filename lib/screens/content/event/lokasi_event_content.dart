import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class LokasiEventContent extends StatelessWidget {
  const LokasiEventContent({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, String>> lokasi = [
      {"nama": "Aceh"},
      {"nama": "Medan"},
      {"nama": "Jakarta"},
      {"nama": "Surabaya"},
      {"nama": "Bandung"},
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 600;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kirim 'isMobile' ke header agar bisa beradaptasi
              _buildHeader(isMobile),
              const SizedBox(height: 20),
              isMobile
                  ? _buildMobileList(lokasi)
                  // Kirim 'constraints' ke tabel agar bisa scroll dengan benar
                  : _buildStylishDesktopTable(lokasi, constraints),
            ],
          ),
        );
      },
    );
  }

  /// Widget untuk header halaman YANG SUDAH RESPONSIVE
  Widget _buildHeader(bool isMobile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          "Lokasi Event",
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        if (isMobile)
          // Tombol kecil (hanya ikon) untuk mobile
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
          // Tombol besar (ikon + teks) untuk tablet/desktop
          ElevatedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.add, size: 18),
            label: const Text("Tambah Lokasi"),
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

  /// Widget untuk daftar lokasi di layar mobile
  Widget _buildMobileList(List<Map<String, String>> lokasi) {
    return Column(
      children: lokasi.asMap().entries.map((entry) {
        final index = entry.key;
        final data = entry.value;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.grey.shade200,
              child: Text(
                "${index + 1}",
                style: TextStyle(
                  color: Colors.grey.shade800,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            title: Text(data["nama"] ?? "", style: GoogleFonts.poppins()),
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

  /// Widget untuk tabel di layar tablet/desktop YANG SUDAH RESPONSIVE
  Widget _buildStylishDesktopTable(
    List<Map<String, String>> lokasi,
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
                    // Beri lebar yang cukup untuk kolom nama
                    SizedBox(
                      width: 400,
                      child: Text("Nama Lokasi", style: headerStyle),
                    ),
                    SizedBox(
                      width: 100,
                      child: Text("Aksi", style: headerStyle),
                    ),
                  ],
                ),
              ),

              // === Baris-baris Data ===
              ...lokasi.asMap().entries.map((entry) {
                final index = entry.key;
                final data = entry.value;
                final isLastItem = index == lokasi.length - 1;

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
                        width: 400,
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
