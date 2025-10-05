// // lib/screens/content/pengaturan/term_and_condition_content.dart

// import 'package:flutter/material.dart';
// import 'package:google_fonts/google_fonts.dart';

// class TermAndConditionContent extends StatelessWidget {
//   const TermAndConditionContent({super.key});

//   @override
//   Widget build(BuildContext context) {
//     // Widget konten utama yang berisi semua teks
//     Widget content = SingleChildScrollView(
//       padding: const EdgeInsets.all(24.0),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           // Judul Utama dan Tanggal Update
//           Text(
//             'Ketentuan Penggunaan Website Penjualan Tiket - Funderland',
//             style: GoogleFonts.poppins(
//               fontSize: 28,
//               fontWeight: FontWeight.bold,
//             ),
//           ),
//           const SizedBox(height: 8),
//           Text(
//             'Terakhir diperbarui: 09 Desember 2024',
//             style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[600]),
//           ),
//           const SizedBox(height: 24),
//           _buildParagraph(
//             'Selamat datang di Website Penjualan Tiket Wahana Funderland. Dengan mengakses atau menggunakan layanan kami, Anda menyetujui untuk terikat oleh Ketentuan Penggunaan ini. Mohon baca dengan saksama sebelum melanjutkan.',
//           ),
//           const Divider(height: 40),

//           // Helper widget agar kode lebih rapi
//           _buildSection(
//             title: 'Definisi',
//             children: [
//               _buildListItem(
//                 'Website Funderland: Platform digital yang menyediakan layanan pembelian tiket untuk wahana permainan.',
//               ),
//               _buildListItem(
//                 'Pengguna: Setiap individu atau entitas yang mengakses dan menggunakan sistem ini.',
//               ),
//               _buildListItem(
//                 'Tiket Elektronik: Bukti pembelian digital yang berisi informasi untuk mengakses wahana Funderland.',
//               ),
//             ],
//           ),
//           _buildSection(
//             title: 'Pendaftaran dan Akun',
//             children: [
//               _buildListItem(
//                 'Pengguna harus mendaftar dengan memberikan informasi yang akurat, seperti nama lengkap, email, dan nomor telepon.',
//               ),
//               _buildListItem(
//                 'Pengguna bertanggung jawab atas keamanan akun dan kata sandi.',
//               ),
//               _buildListItem(
//                 'Penggunaan akun untuk aktivitas ilegal atau melanggar ketentuan ini dilarang dan dapat mengakibatkan penangguhan akun.',
//               ),
//             ],
//           ),
//           _buildSection(
//             title: 'Pembelian Tiket',
//             children: [
//               _buildListItem(
//                 'Semua pembelian tiket bersifat final dan tidak dapat dikembalikan, kecuali dinyatakan lain dalam kebijakan pengembalian kami.',
//               ),
//               _buildListItem(
//                 'Tiket hanya berlaku untuk tanggal dan waktu yang tertera pada tiket.',
//               ),
//               _buildListItem(
//                 'Tiket tidak dapat dipindahtangankan kecuali diizinkan secara eksplisit oleh Funderland.',
//               ),
//             ],
//           ),
//           _buildSection(
//             title: 'Penggunaan Tiket',
//             children: [
//               _buildListItem(
//                 'Tiket elektronik harus ditunjukkan pada saat masuk ke wahana, baik dalam bentuk digital maupun cetak.',
//               ),
//               _buildListItem(
//                 'Tiket hanya dapat digunakan oleh pemegang tiket yang namanya terdaftar di sistem.',
//               ),
//               _buildListItem(
//                 'Pemalsuan tiket adalah tindakan ilegal dan dapat dikenakan sanksi hukum.',
//               ),
//             ],
//           ),
//           _buildSection(
//             title: 'Kebijakan Pengembalian dan Pembatalan',
//             children: [
//               _buildParagraph(
//                 'Pembatalan pembelian tiket hanya diperbolehkan dalam kondisi tertentu, seperti:',
//               ),
//               _buildListItem(
//                 'Wahana ditutup karena alasan operasional.',
//                 isSubItem: true,
//               ),
//               _buildListItem(
//                 'Kesalahan teknis yang dilakukan oleh sistem Funderland.',
//                 isSubItem: true,
//               ),
//               _buildParagraph(
//                 'Untuk permintaan pengembalian, pengguna harus mengajukan klaim melalui +62 821 6754 4277 dalam waktu 24 jam sejak tanggal pembelian.',
//               ),
//             ],
//           ),
//           _buildSection(
//             title: 'Kontak Kami',
//             children: [
//               _buildParagraph(
//                 'Jika Anda memiliki pertanyaan, keluhan, atau memerlukan bantuan, hubungi kami di:',
//               ),
//               const SizedBox(height: 16),
//               _buildContactItem(
//                 Icons.email_outlined,
//                 "Email",
//                 "funderland.indo@gmail.com",
//               ),
//               _buildContactItem(
//                 Icons.phone_outlined,
//                 "Telepon",
//                 "+62 821 6754 4277",
//               ),
//               _buildContactItem(
//                 Icons.location_on_outlined,
//                 "Alamat",
//                 "Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H, Kec. Penjaringan, DKI Jakarta 14470",
//               ),
//             ],
//           ),
//         ],
//       ),
//     );

//     // LayoutBuilder untuk tampilan responsif
//     return LayoutBuilder(
//       builder: (context, constraints) {
//         if (constraints.maxWidth > 800) {
//           // Tampilan Desktop
//           return Center(
//             child: ConstrainedBox(
//               constraints: const BoxConstraints(maxWidth: 900),
//               child: Card(
//                 elevation: 2,
//                 margin: const EdgeInsets.all(24),
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//                 child: content,
//               ),
//             ),
//           );
//         } else {
//           // Tampilan Mobile
//           return content;
//         }
//       },
//     );
//   }

//   // Widget helper untuk membuat judul setiap seksi
//   Widget _buildSection({
//     required String title,
//     required List<Widget> children,
//   }) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           title,
//           style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600),
//         ),
//         const SizedBox(height: 16),
//         ...children,
//         const Divider(height: 40),
//       ],
//     );
//   }

//   // Widget helper untuk membuat paragraf biasa
//   Widget _buildParagraph(String text) {
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 16.0),
//       child: Text(
//         text,
//         style: GoogleFonts.lato(
//           fontSize: 16,
//           height: 1.5,
//           color: Colors.black87,
//         ),
//         textAlign: TextAlign.justify,
//       ),
//     );
//   }

//   // Widget helper untuk membuat item list dengan bullet point
//   Widget _buildListItem(String text, {bool isSubItem = false}) {
//     return Padding(
//       padding: EdgeInsets.only(left: isSubItem ? 16.0 : 0, bottom: 12.0),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           const Text(
//             "• ",
//             style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
//           ),
//           Expanded(
//             child: Text(
//               text,
//               style: GoogleFonts.lato(
//                 fontSize: 16,
//                 height: 1.5,
//                 color: Colors.black87,
//               ),
//               textAlign: TextAlign.justify,
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // Widget helper untuk menampilkan info kontak
//   Widget _buildContactItem(IconData icon, String label, String value) {
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 12.0),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Icon(icon, color: Colors.grey.shade700, size: 20),
//           const SizedBox(width: 16),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   label,
//                   style: GoogleFonts.poppins(
//                     fontWeight: FontWeight.bold,
//                     fontSize: 16,
//                   ),
//                 ),
//                 const SizedBox(height: 2),
//                 Text(
//                   value,
//                   style: GoogleFonts.lato(fontSize: 16, color: Colors.black87),
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
