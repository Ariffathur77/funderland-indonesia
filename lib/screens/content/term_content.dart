// lib/screens/content/pengaturan/term_and_condition_content.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

class TermAndConditionContent extends StatelessWidget {
  const TermAndConditionContent({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final sizes = AppSizes.of(context);

    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile = ResponsiveHelper.isMobile(context) || isMobileSmall;
    final isTablet = ResponsiveHelper.isTablet(context);

    // ✅ FULL WIDTH padding
    final double hPad = sizes.hPadding;
    final double gap = sizes.gapMd;
    final double gapLg = sizes.gapLg;

    final EdgeInsets pagePad = EdgeInsets.fromLTRB(
      hPad,
      isMobile ? 16 : 18,
      hPad,
      isMobile ? 22 : 28,
    );

    // typography
    final double titleSize = isMobileSmall
        ? 18
        : (isMobile ? 22 : (isTablet ? 28 : 30));
    final double subtitleSize = isMobileSmall ? 12 : (isMobile ? 13 : 14);
    final double sectionTitleSize = isMobileSmall ? 18 : (isMobile ? 20 : 22);
    final double paragraphSize = isMobileSmall ? 13.5 : (isMobile ? 14.5 : 16);

    // card/container
    final double radius = sizes.radius;
    final double cardPad = isMobileSmall ? 16 : sizes.cardPadding;

    final lastUpdated = DateFormat(
      'dd MMMM yyyy',
      'id_ID',
    ).format(DateTime.now());

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FB),
      body: ListView(
        padding: pagePad,
        children: [
          Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: theme.dividerColor.withOpacity(0.10)),
                color: cs.surface,
              ),
              padding: EdgeInsets.all(cardPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ✅ Header seperti screenshot (simple)
                  Text(
                    'Syarat & Ketentuan',
                    style: GoogleFonts.poppins(
                      fontSize: titleSize,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Funderland Indonesia',
                    style: GoogleFonts.poppins(
                      fontSize: isMobileSmall ? 13 : 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Terakhir diperbarui: $lastUpdated',
                    style: GoogleFonts.poppins(
                      fontSize: subtitleSize,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  SizedBox(height: gapLg),

                  _buildParagraph(
                    'Dengan mengakses atau menggunakan platform Funderland, Anda dianggap telah membaca dan menyetujui syarat & ketentuan berikut.',
                    fontSize: paragraphSize,
                  ),

                  SizedBox(height: gapLg),

                  // ✅ Section: Pendaftaran dan Akun
                  _buildSection(
                    title: 'Pendaftaran dan Akun',
                    titleSize: sectionTitleSize,
                    gap: gap,
                    children: [
                      _buildParagraph(
                        'Pengguna harus mendaftar dengan memberikan informasi yang akurat, seperti nama lengkap, email, dan nomor telepon.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Pengguna bertanggung jawab atas keamanan akun dan kata sandi.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Penggunaan akun untuk aktivitas ilegal atau melanggar ketentuan ini dilarang dan dapat mengakibatkan penangguhan akun.',
                        fontSize: paragraphSize,
                      ),
                    ],
                  ),

                  // ✅ Section: Pembelian Tiket
                  _buildSection(
                    title: 'Pembelian Tiket',
                    titleSize: sectionTitleSize,
                    gap: gap,
                    children: [
                      _buildParagraph(
                        'Semua pembelian tiket bersifat final dan tidak dapat dikembalikan, kecuali dinyatakan lain dalam kebijakan pengembalian kami.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Tiket hanya berlaku untuk tanggal dan waktu yang tertera pada tiket.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Tiket tidak dapat dipindahtangankan kecuali diizinkan secara eksplisit oleh Funderland.',
                        fontSize: paragraphSize,
                      ),
                    ],
                  ),

                  // ✅ Section: Harga dan Pembayaran (yang ada di screenshot)
                  _buildSection(
                    title: 'Harga dan Pembayaran',
                    titleSize: sectionTitleSize,
                    gap: gap,
                    children: [
                      _buildParagraph(
                        'Semua harga tiket tercantum dalam mata uang Rupiah dan sudah termasuk pajak.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Pembayaran dilakukan melalui saluran pembayaran resmi yang tersedia di platform.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Jika pembayaran gagal tetapi saldo terpotong, harap segera hubungi layanan pelanggan kami.',
                        fontSize: paragraphSize,
                      ),
                    ],
                  ),

                  // ✅ Section: Penggunaan Tiket (yang ada di screenshot)
                  _buildSection(
                    title: 'Penggunaan Tiket',
                    titleSize: sectionTitleSize,
                    gap: gap,
                    children: [
                      _buildParagraph(
                        'Tiket elektronik harus ditunjukkan pada saat masuk ke wahana, baik dalam bentuk digital maupun cetak.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Tiket hanya dapat digunakan oleh pemegang tiket yang namanya terdaftar di sistem.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Pemalsuan tiket adalah tindakan ilegal dan dapat dikenakan sanksi hukum.',
                        fontSize: paragraphSize,
                      ),
                    ],
                  ),

                  // ✅ Section: Kebijakan Pengembalian dan Pembatalan (yang ada di screenshot)
                  _buildSection(
                    title: 'Kebijakan Pengembalian dan Pembatalan',
                    titleSize: sectionTitleSize,
                    gap: gap,
                    showDivider: false,
                    children: [
                      _buildParagraph(
                        'Pembatalan pembelian tiket hanya diperbolehkan dalam kondisi tertentu, seperti:',
                        fontSize: paragraphSize,
                      ),
                      _buildBulletLine(
                        'Wahana ditutup karena alasan operasional.',
                        fontSize: paragraphSize,
                      ),
                      _buildBulletLine(
                        'Kesalahan teknis yang dilakukan oleh sistem Funderland.',
                        fontSize: paragraphSize,
                      ),
                      _buildParagraph(
                        'Untuk permintaan pengembalian, pengguna harus mengajukan klaim melalui +62 821 6754 4277 dalam waktu 24 jam sejak tanggal pembelian.',
                        fontSize: paragraphSize,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================
  // HELPERS
  // =========================

  Widget _buildSection({
    required String title,
    required double titleSize,
    required List<Widget> children,
    required double gap,
    bool showDivider = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: gap),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: titleSize,
            fontWeight: FontWeight.w900,
          ),
        ),
        SizedBox(height: gap),
        ...children,
        if (showDivider) Divider(height: gap * 2),
      ],
    );
  }

  Widget _buildParagraph(String text, {required double fontSize}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: Text(
        text,
        style: GoogleFonts.lato(
          fontSize: fontSize,
          height: 1.6,
          color: Colors.black87,
        ),
        textAlign: TextAlign.left, // ✅ lebih mirip screenshot
      ),
    );
  }

  Widget _buildBulletLine(String text, {required double fontSize}) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '- ',
            style: GoogleFonts.lato(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              height: 1.6,
              color: Colors.black87,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.lato(
                fontSize: fontSize,
                height: 1.6,
                color: Colors.black87,
              ),
              textAlign: TextAlign.left,
            ),
          ),
        ],
      ),
    );
  }
}
