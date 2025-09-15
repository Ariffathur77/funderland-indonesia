import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:ui'; // Diperlukan untuk BackdropFilter

class PenjualanTiketContent extends StatelessWidget {
  const PenjualanTiketContent({super.key});

  @override
  Widget build(BuildContext context) {
    // Tambahkan data 'rating'
    final events = [
      {
        "title": "DINO PLANET TANJUNG PINANG",
        "venue": "13 SEPTEMBER - 12 OKTOBER",
        "location": "Tanjung Pinang City Center",
        "price": "Rp 75.000",
        "image":
            "https://images.unsplash.com/photo-1514525253161-7a46d19cd819?ixlib=rb-4.0.3&auto=format&fit=crop&w=800&q=80",
        "rating": "4.8",
      },
      {
        "title": "FESTIVAL MUSIK MERDEKA",
        "venue": "20 AGUSTUS",
        "location": "Mega Mall Batam Center",
        "price": "Rp 120.000",
        "image":
            "https://images.unsplash.com/photo-1514525253161-7a46d19cd819?ixlib=rb-4.0.3&auto=format&fit=crop&w=800&q=80",
        "rating": "4.9",
      },
      {
        "title": "KIDS PLAYGROUND FAIR",
        "venue": "1 - 7 SEPTEMBER",
        "location": "Botania 2 Mall",
        "price": "Rp 50.000",
        "image":
            "https://images.unsplash.com/photo-1514525253161-7a46d19cd819?ixlib=rb-4.0.3&auto=format&fit=crop&w=800&q=80",
        "rating": "4.7",
      },
      {
        "title": "BAZAAR KULINER MEDAN",
        "venue": "15 - 22 SEPTEMBER",
        "location": "Plaza Medan Fair",
        "price": "GRATIS MASUK",
        "image":
            "https://images.unsplash.com/photo-1514525253161-7a46d19cd819?ixlib=rb-4.0.3&auto=format&fit=crop&w=800&q=80",
        "rating": "4.6",
      },
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 450, // Sedikit lebih lebar agar terlihat premium
          mainAxisSpacing: 24,
          crossAxisSpacing: 24,
          childAspectRatio: 1.2, // Kartu lebih tinggi, cocok untuk desain ini
        ),
        itemCount: events.length,
        itemBuilder: (context, index) {
          final event = events[index];

          // --- DESAIN KARTU BARU DIMULAI DI SINI ---
          return InkWell(
            onTap: () {
              // TODO: Arahkan ke halaman detail event
              print("Card ${event['title']} diklik!");
            },
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              elevation: 5,
              child: Stack(
                fit: StackFit.expand, // Membuat Stack memenuhi area Card
                children: [
                  // 1. Latar Belakang Gambar
                  Image.network(event['image']!, fit: BoxFit.cover),

                  // 2. Gradien Hitam di Bawah (untuk keterbacaan teks)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 150, // Tinggi area gradien
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withOpacity(0.8),
                            Colors.black.withOpacity(0.0),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 3. Konten Teks (Harga, Rating, Judul, Lokasi)
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Bagian Atas: Rating & Harga
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildInfoChip(
                                icon: Icons.star,
                                text: event['rating']!,
                                iconColor: Colors.yellow,
                              ),
                              _buildInfoChip(text: event['price']!),
                            ],
                          ),

                          // Bagian Bawah: Judul & Lokasi
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event['title']!,
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  shadows: [
                                    Shadow(
                                      blurRadius: 2,
                                      color: Colors.black.withOpacity(0.5),
                                    ),
                                  ],
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on,
                                    color: Colors.white70,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      event['location']!,
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: Colors.white70,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Widget helper untuk membuat "Pill" / "Chip"
  Widget _buildInfoChip({String? text, IconData? icon, Color? iconColor}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.3),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              if (icon != null)
                Icon(icon, color: iconColor ?? Colors.white, size: 14),
              if (icon != null && text != null) const SizedBox(width: 4),
              if (text != null)
                Text(
                  text,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
