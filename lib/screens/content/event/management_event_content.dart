import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ManagementEventContent extends StatelessWidget {
  const ManagementEventContent({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> events = [
      {
        "title": "Dino & Friends Gorontalo",
        "location": "Gorontalo",
        "start": "1 Jan 2025",
        "end": "3 Mar 2025",
        "category": "Dinoland",
        "price": 40000,
        "image": "https://picsum.photos/id/1018/400/200",
      },
      {
        "title": "Dino & Friends Pangkalan Bun",
        "location": "Pangkalan Bun",
        "start": "7 Feb 2025",
        "end": "10 Mar 2025",
        "category": "Dinoland",
        "price": 40000,
        "image": "https://picsum.photos/id/1024/400/200",
      },
      // tambah event lain kalau perlu
    ];

    // LayoutBuilder tetap di luar untuk mendapatkan lebar total layar
    return LayoutBuilder(
      builder: (context, constraints) {
        final double totalWidth = constraints.maxWidth;
        const double spacing = 12.0;

        // Breakpoint tetap berdasarkan lebar total layar
        final bool isMobile = totalWidth < 600;

        // ===== PERBAIKAN PERHITUNGAN LEBAR ADA DI SINI =====
        // Dihitung padding horizontal total (kiri + kanan)
        final double horizontalPadding = spacing * 2;
        // Lebar bersih untuk konten setelah dikurangi padding
        final double contentWidth = totalWidth - horizontalPadding;

        // Lebar kartu dihitung berdasarkan 'contentWidth' yang sudah benar
        final double cardWidth = isMobile
            ? contentWidth // Untuk mobile, lebar kartu adalah lebar konten
            : (contentWidth - spacing) /
                  2; // Untuk tablet, lebar konten dibagi 2 dikurangi 1 spasi tengah
        // ======================================================

        return SingleChildScrollView(
          padding: const EdgeInsets.all(spacing),
          child: Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: events.map((event) {
              return SizedBox(
                width: cardWidth,
                child: _eventCard(event, isMobile),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _eventCard(Map<String, dynamic> event, bool isMobile) {
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min, // Agar tinggi Card pas dengan konten
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Image.network(
              event["image"],
              width: double.infinity,
              height: 150,
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event["title"],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "Location: ${event["location"]}\n"
                  "Start: ${event["start"]}\n"
                  "End: ${event["end"]}\n"
                  "Category: ${event["category"]}",
                  style: GoogleFonts.poppins(fontSize: 13),
                ),
                const SizedBox(height: 10),
                Text(
                  "Rp ${event["price"]}",
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
                const SizedBox(height: 14),
                if (isMobile) ...[
                  // Tampilan Tombol untuk Mobile (Tetap Sama)
                  _actionButtonFull("Edit Event", Colors.orange),
                  const SizedBox(height: 8),
                  _actionButtonFull("Edit Schedule", Colors.blue),
                  const SizedBox(height: 8),
                  _actionButtonFull("Edit Multi Harga", Colors.green),
                  const SizedBox(height: 8),
                  _actionButtonFull("View History", Colors.teal),
                ] else ...[
                  // Tampilan Tombol 2x2 untuk Tablet/Desktop
                  Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _actionButtonGrid(
                              "Edit Event",
                              Colors.orange,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _actionButtonGrid(
                              "Edit Schedule",
                              Colors.blue,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _actionButtonGrid(
                              "Edit Multi Harga",
                              Colors.green,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _actionButtonGrid(
                              "View History",
                              Colors.teal,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Tombol full-width untuk mobile
  Widget _actionButtonFull(String text, Color color) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () {},
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(text, style: GoogleFonts.poppins(fontSize: 13)),
      ),
    );
  }

  // Helper widget BARU untuk tombol di dalam grid 2x2
  Widget _actionButtonGrid(String text, Color color) {
    return ElevatedButton(
      onPressed: () {},
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(fontSize: 13),
      ),
    );
  }
}
