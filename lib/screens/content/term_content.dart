// lib/screens/content/pengaturan/term_and_condition_content.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

class TermAndConditionContent extends StatelessWidget {
  const TermAndConditionContent({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sizes = AppSizes.of(context);

    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile = ResponsiveHelper.isMobile(context) || isMobileSmall;
    final isTablet = ResponsiveHelper.isTablet(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    // paddings
    final double pad = sizes.cardPadding; // 12/16/20/24
    final EdgeInsets pagePad = EdgeInsets.all(isMobileSmall ? 16 : pad);

    // typography
    final double titleSize = isMobileSmall
        ? 18
        : (isMobile ? 22 : (isTablet ? 26 : 28));
    final double subtitleSize = isMobileSmall ? 12 : (isMobile ? 13 : 14);
    final double sectionTitleSize = isMobileSmall ? 16 : (isMobile ? 18 : 20);
    final double paragraphSize = isMobileSmall ? 13.5 : 16;

    // card/container
    final double radius = sizes.radius; // 10/12/14/16
    final double gap = sizes.gapMd; // 16

    Widget content = SingleChildScrollView(
      padding: pagePad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Judul Utama dan Tanggal Update
          Text(
            'Ketentuan Penggunaan Website Penjualan Tiket - Funderland',
            style: GoogleFonts.poppins(
              fontSize: titleSize,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Terakhir diperbarui: 09 Desember 2024',
            style: GoogleFonts.poppins(
              fontSize: subtitleSize,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: gap),

          _buildParagraph(
            'Selamat datang di Website Penjualan Tiket Wahana Funderland. Dengan mengakses atau menggunakan layanan kami, Anda menyetujui untuk terikat oleh Ketentuan Penggunaan ini. Mohon baca dengan saksama sebelum melanjutkan.',
            fontSize: paragraphSize,
          ),
          const Divider(height: 40),

          _buildSection(
            title: 'Definisi',
            titleSize: sectionTitleSize,
            children: [
              _buildListItem(
                'Website Funderland: Platform digital yang menyediakan layanan pembelian tiket untuk wahana permainan.',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Pengguna: Setiap individu atau entitas yang mengakses dan menggunakan sistem ini.',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Tiket Elektronik: Bukti pembelian digital yang berisi informasi untuk mengakses wahana Funderland.',
                fontSize: paragraphSize,
              ),
            ],
          ),

          _buildSection(
            title: 'Pendaftaran dan Akun',
            titleSize: sectionTitleSize,
            children: [
              _buildListItem(
                'Pengguna harus mendaftar dengan memberikan informasi yang akurat, seperti nama lengkap, email, dan nomor telepon.',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Pengguna bertanggung jawab atas keamanan akun dan kata sandi.',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Penggunaan akun untuk aktivitas ilegal atau melanggar ketentuan ini dilarang dan dapat mengakibatkan penangguhan akun.',
                fontSize: paragraphSize,
              ),
            ],
          ),

          _buildSection(
            title: 'Pembelian Tiket',
            titleSize: sectionTitleSize,
            children: [
              _buildListItem(
                'Semua pembelian tiket bersifat final dan tidak dapat dikembalikan, kecuali dinyatakan lain dalam kebijakan pengembalian kami.',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Tiket hanya berlaku untuk tanggal dan waktu yang tertera pada tiket.',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Tiket tidak dapat dipindahtangankan kecuali diizinkan secara eksplisit oleh Funderland.',
                fontSize: paragraphSize,
              ),
            ],
          ),

          _buildSection(
            title: 'Penggunaan Tiket',
            titleSize: sectionTitleSize,
            children: [
              _buildListItem(
                'Tiket elektronik harus ditunjukkan pada saat masuk ke wahana, baik dalam bentuk digital maupun cetak.',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Tiket hanya dapat digunakan oleh pemegang tiket yang namanya terdaftar di sistem.',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Pemalsuan tiket adalah tindakan ilegal dan dapat dikenakan sanksi hukum.',
                fontSize: paragraphSize,
              ),
            ],
          ),

          _buildSection(
            title: 'Kebijakan Pengembalian dan Pembatalan',
            titleSize: sectionTitleSize,
            children: [
              _buildParagraph(
                'Pembatalan pembelian tiket hanya diperbolehkan dalam kondisi tertentu, seperti:',
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Wahana ditutup karena alasan operasional.',
                isSubItem: true,
                fontSize: paragraphSize,
              ),
              _buildListItem(
                'Kesalahan teknis yang dilakukan oleh sistem Funderland.',
                isSubItem: true,
                fontSize: paragraphSize,
              ),
              _buildParagraph(
                'Untuk permintaan pengembalian, pengguna harus mengajukan klaim melalui +62 821 6754 4277 dalam waktu 24 jam sejak tanggal pembelian.',
                fontSize: paragraphSize,
              ),
            ],
          ),

          _buildSection(
            title: 'Kontak Kami',
            titleSize: sectionTitleSize,
            children: [
              _buildParagraph(
                'Jika Anda memiliki pertanyaan, keluhan, atau memerlukan bantuan, hubungi kami di:',
                fontSize: paragraphSize,
              ),
              const SizedBox(height: 12),

              _buildContactItem(
                Icons.email_outlined,
                "Email",
                "funderland.indo@gmail.com",
                fontSize: paragraphSize,
              ),

              _buildContactItem(
                Icons.phone_outlined,
                "Telepon",
                "+62 821 6754 4277",
                fontSize: paragraphSize,
              ),
              _buildContactItem(
                Icons.location_on_outlined,
                "Alamat",
                "Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H, Kec. Penjaringan, DKI Jakarta 14470",
                fontSize: paragraphSize,
              ),
            ],
          ),

          // bottom space
          SizedBox(height: isMobile ? 10 : 16),
        ],
      ),
    );

    // ✅ Desktop/Tablet: center + card. Mobile: plain.
    if (isDesktop || isTablet) {
      final maxW = isDesktop ? 980.0 : 900.0;

      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: Card(
            elevation: 1.5,
            margin: EdgeInsets.all(isDesktop ? 24 : 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
            ),
            color: theme.colorScheme.surface,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: content,
            ),
          ),
        ),
      );
    }

    return content;
  }

  // =========================
  // HELPERS
  // =========================

  Widget _buildSection({
    required String title,
    required double titleSize,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: titleSize,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        ...children,
        const Divider(height: 40),
      ],
    );
  }

  Widget _buildParagraph(String text, {required double fontSize}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: Text(
        text,
        style: GoogleFonts.lato(
          fontSize: fontSize,
          height: 1.55,
          color: Colors.black87,
        ),
        textAlign: TextAlign.justify,
      ),
    );
  }

  Widget _buildListItem(
    String text, {
    bool isSubItem = false,
    required double fontSize,
  }) {
    return Padding(
      padding: EdgeInsets.only(left: isSubItem ? 16.0 : 0, bottom: 10.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "• ",
            style: GoogleFonts.lato(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              height: 1.55,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.lato(
                fontSize: fontSize,
                height: 1.55,
                color: Colors.black87,
              ),
              textAlign: TextAlign.justify,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactItem(
    IconData icon,
    String label,
    String value, {
    required double fontSize,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.grey.shade700, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: fontSize,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.lato(
                    fontSize: fontSize,
                    height: 1.45,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
